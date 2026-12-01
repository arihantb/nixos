package main

import (
	"bytes"
	"encoding/binary"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net"
	"net/url"
	"os"
	"os/exec"
	"os/signal"
	"path/filepath"
	"strings"
	"syscall"
	"time"
	"unicode"
	"unicode/utf8"
	"unsafe"
)

type theme struct {
	Background, Border, Text, Hint, Error string // rrggbb
	DoubleBorder                          bool
}

type session struct {
	ID, Title, Command string
	Theme              theme
}

type config struct {
	DefaultUser, CacheDir string
	Marker                string // exists while we run; left behind by a crash
	Poweroff, Reboot      []string
	Sessions              []session // the first one is the default
}

// ---- greetd protocol: 32-bit native-endian length, then JSON ----

type request struct {
	Type     string   `json:"type"`
	Username string   `json:"username,omitempty"`
	Response *string  `json:"response,omitempty"`
	Cmd      []string `json:"cmd,omitempty"`
	Env      []string `json:"env,omitempty"`
}

type response struct {
	Type            string `json:"type"`
	ErrorType       string `json:"error_type"`
	Description     string `json:"description"`
	AuthMessageType string `json:"auth_message_type"`
	AuthMessage     string `json:"auth_message"`
}

var errAuth = errors.New("wrong password")

func call(c net.Conn, req request) (response, error) {
	var res response
	body, err := json.Marshal(req)
	if err != nil {
		return res, err
	}
	msg := binary.NativeEndian.AppendUint32(nil, uint32(len(body)))
	if _, err = c.Write(append(msg, body...)); err != nil {
		return res, err
	}
	head := make([]byte, 4)
	if _, err = io.ReadFull(c, head); err != nil {
		return res, err
	}
	n := binary.NativeEndian.Uint32(head)
	if n > 1<<20 {
		return res, errors.New("oversized reply from greetd")
	}
	body = make([]byte, n)
	if _, err = io.ReadFull(c, body); err != nil {
		return res, err
	}
	if err = json.Unmarshal(body, &res); err != nil {
		return res, err
	}
	if res.Type == "error" {
		if res.ErrorType == "auth_error" {
			return res, errAuth
		}
		return res, errors.New(res.Description)
	}
	return res, nil
}

// login authenticates and tells greetd to start the session once we exit.
func login(user, password string, s session) (err error) {
	c, err := net.Dial("unix", os.Getenv("GREETD_SOCK"))
	if err != nil {
		return err
	}
	defer c.Close()
	defer func() {
		if err != nil {
			call(c, request{Type: "cancel_session"})
		}
	}()

	res, err := call(c, request{Type: "create_session", Username: user})
	answered := false
	for err == nil && res.Type == "auth_message" {
		reply := request{Type: "post_auth_message_response"}
		switch res.AuthMessageType {
		case "secret":
			if answered {
				return fmt.Errorf("unsupported prompt: %s", res.AuthMessage)
			}
			answered = true
			reply.Response = &password
		case "visible":
			return fmt.Errorf("unsupported prompt: %s", res.AuthMessage)
		}
		res, err = call(c, reply)
	}
	if err != nil {
		return err
	}
	_, err = call(c, request{
		Type: "start_session",
		Cmd:  []string{s.Command},
		Env:  []string{"XDG_SESSION_TYPE=wayland", "XDG_CURRENT_DESKTOP=Hyprland"},
	})
	return err
}

// ---- terminal ----

func ioctl(fd, req uintptr, arg unsafe.Pointer) error {
	if _, _, e := syscall.Syscall(syscall.SYS_IOCTL, fd, req, uintptr(arg)); e != 0 {
		return e
	}
	return nil
}

// rawMode turns off echo, line editing and signal keys; the returned function undoes it.
func rawMode() (func(), error) {
	var old syscall.Termios
	if err := ioctl(0, syscall.TCGETS, unsafe.Pointer(&old)); err != nil {
		return nil, err
	}
	raw := old
	raw.Iflag &^= syscall.IXON | syscall.ICRNL | syscall.INLCR | syscall.IGNCR | syscall.ISTRIP | syscall.BRKINT
	raw.Lflag &^= syscall.ECHO | syscall.ECHONL | syscall.ICANON | syscall.ISIG | syscall.IEXTEN
	raw.Cc[syscall.VMIN], raw.Cc[syscall.VTIME] = 1, 0
	if err := ioctl(0, syscall.TCSETS, unsafe.Pointer(&raw)); err != nil {
		return nil, err
	}
	return func() { ioctl(0, syscall.TCSETS, unsafe.Pointer(&old)) }, nil
}

func size() (rows, cols int) {
	var ws struct{ Row, Col, X, Y uint16 }
	if ioctl(1, syscall.TIOCGWINSZ, unsafe.Pointer(&ws)) != nil || ws.Row < 8 || ws.Col < 20 {
		return 25, 80
	}
	return int(ws.Row), int(ws.Col)
}

// Keys are printable runes or one of these.
const (
	keyEnter = -(iota + 1)
	keyTab
	keyEsc
	keyBackspace
	keyClear
	keyUp
	keyDown
	keyTheme
	keyReboot
	keyPoweroff
)

var sequences = []struct {
	seq string
	key rune
}{
	{"\x1b[[C", keyTheme}, {"\x1bOR", keyTheme}, {"\x1b[13~", keyTheme},
	{"\x1b[23~", keyReboot}, {"\x1b[24~", keyPoweroff},
	{"\x1b[A", keyUp}, {"\x1bOA", keyUp}, {"\x1b[B", keyDown}, {"\x1bOB", keyDown},
}

func parseKeys(b []byte) (keys []rune) {
next:
	for len(b) > 0 {
		if b[0] == 0x1b {
			for _, s := range sequences {
				if bytes.HasPrefix(b, []byte(s.seq)) {
					keys, b = append(keys, s.key), b[len(s.seq):]
					continue next
				}
			}
			if len(b) == 1 {
				return append(keys, keyEsc)
			}
			// Unknown sequence: skip it whole, so it can't end up in the text box.
			i := 2
			if b[1] == '[' {
				if i < len(b) && b[i] == '[' { // Linux console F1-F5
					i++
				}
				for i < len(b) && (b[i] < 0x40 || b[i] > 0x7e) {
					i++
				}
				i++
			} else if b[1] == 'O' {
				i++
			}
			b = b[min(i, len(b)):]
			continue
		}
		r, n := utf8.DecodeRune(b)
		b = b[n:]
		switch {
		case r == '\r' || r == '\n':
			keys = append(keys, keyEnter)
		case r == '\t':
			keys = append(keys, keyTab)
		case r == 0x7f || r == 0x08:
			keys = append(keys, keyBackspace)
		case r == 0x15: // Ctrl+U
			keys = append(keys, keyClear)
		case r != utf8.RuneError && unicode.IsPrint(r):
			keys = append(keys, r)
		}
	}
	return keys
}

// ---- screen ----

type mode int

const (
	modePassword mode = iota
	modeUser
	modeTheme
)

type ui struct {
	cfg     config
	mode    mode
	back    mode // where the theme list returns to
	user    string
	input   []rune
	current int  // selected session
	saved   int  // session to go back to when the theme list is cancelled
	chosen  bool // picked with F3, so don't replace it when the user changes
	failed  bool // red outline
	busy    bool
	message string
}

// Palette slots used on the console.
const (
	colBackground = 0
	colError      = 1
	colBorder     = 2
	colHint       = 6
	colText       = 7
)

func fg(slot int) string { return fmt.Sprintf("\x1b[0;3%d;40m", slot) }

func clean(s string, width int) string {
	var out []rune
	for _, r := range s {
		if unicode.IsPrint(r) && len(out) < width {
			out = append(out, r)
		}
	}
	return string(out)
}

func (u *ui) draw() {
	t := u.cfg.Sessions[u.current].Theme
	rows, cols := size()
	var b strings.Builder

	b.WriteString("\x1b[?25l")
	for slot, colour := range map[int]string{
		colBackground: t.Background, colError: t.Error, colBorder: t.Border,
		colHint: t.Hint, colText: t.Text,
	} {
		fmt.Fprintf(&b, "\x1b]P%x%s", slot, colour)
	}
	b.WriteString(fg(colText) + "\x1b[2J")
	at := func(row, col int) { fmt.Fprintf(&b, "\x1b[%d;%dH", row, col) }

	title, lines := u.user, []string{""}
	switch u.mode {
	case modeUser:
		title = "username"
	case modeTheme:
		title, lines = "theme", nil
		for _, s := range u.cfg.Sessions {
			lines = append(lines, s.Title)
		}
	}

	w := min(36, cols-2) // outer width
	x, y := (cols-w)/2+1, max((rows-len(lines)-2)/2+1, 1)

	border := []rune("┌─┐│└┘")
	if t.DoubleBorder {
		border = []rune("╔═╗║╚╝")
	}
	edge := fg(colBorder)
	if u.failed {
		edge = fg(colError)
	}
	dash := func(n int) string { return strings.Repeat(string(border[1]), max(n, 0)) }

	title = clean(title, w-4)
	at(y, x)
	b.WriteString(edge + string(border[0]) + dash(1) + title + dash(w-3-utf8.RuneCountInString(title)) + string(border[2]))
	for i, l := range lines {
		at(y+1+i, x)
		b.WriteString(edge + string(border[3]))
		at(y+1+i, x+w-1)
		b.WriteString(string(border[3]))
		if u.mode == modeTheme {
			at(y+1+i, x+2)
			mark := "  "
			if i == u.current {
				mark = "> "
			}
			b.WriteString(fg(colText) + mark + clean(l, w-6))
		}
	}
	at(y+1+len(lines), x)
	b.WriteString(edge + string(border[4]) + dash(w-2) + string(border[5]))

	if u.message != "" {
		m := clean(u.message, cols-2)
		at(y+3+len(lines), (cols-utf8.RuneCountInString(m))/2+1)
		b.WriteString(fg(colError) + m)
	}

	hints := "Tab: switch user   F3: switch theme   F11: reboot   F12: power off"
	switch u.mode {
	case modeUser:
		hints = "Enter: continue   Esc: back   F3: switch theme   F11: reboot   F12: power off"
	case modeTheme:
		hints = "Up/Down: switch theme   Enter: select   Esc: cancel"
	}
	at(rows, 2)
	b.WriteString(fg(colHint) + clean(hints, cols-2))

	if u.mode != modeTheme {
		text := u.input
		if u.mode == modePassword {
			text = []rune(strings.Repeat("*", len(u.input)))
		}
		if room := w - 5; len(text) > room { // keep the end visible
			text = text[len(text)-room:]
		}
		at(y+1, x+2)
		b.WriteString(fg(colText) + string(text))
		if !u.busy {
			b.WriteString("\x1b[?25h")
		}
	}
	os.Stdout.WriteString(b.String())
}

// ---- remembered desktop per user ----

func (u *ui) cacheFile(user string) string {
	return filepath.Join(u.cfg.CacheDir, "session-"+url.PathEscape(user))
}

func (u *ui) setUser(user string) {
	u.user = user
	if u.chosen {
		return
	}
	u.current = 0
	id, _ := os.ReadFile(u.cacheFile(user))
	for i, s := range u.cfg.Sessions {
		if s.ID == string(id) {
			u.current = i
		}
	}
}

func (u *ui) run(cmd []string) {
	if err := exec.Command(cmd[0], cmd[1:]...).Run(); err != nil {
		u.message = "could not run " + strings.Join(cmd, " ")
	}
}

// key handles one key; it returns true when the password should be checked.
func (u *ui) key(k rune) bool {
	switch k {
	case keyReboot, keyPoweroff:
		if u.mode != modeTheme {
			u.run(map[rune][]string{keyReboot: u.cfg.Reboot, keyPoweroff: u.cfg.Poweroff}[k])
		}
		return false
	case keyTheme:
		if u.mode != modeTheme {
			u.back, u.mode, u.saved = u.mode, modeTheme, u.current
			return false
		}
		k = keyDown // F3 again: next theme
	}

	if u.mode == modeTheme {
		n := len(u.cfg.Sessions)
		switch k {
		case keyUp:
			u.current = (u.current + n - 1) % n
		case keyDown, keyTab:
			u.current = (u.current + 1) % n
		case keyEnter:
			u.mode, u.chosen = u.back, true
		case keyEsc:
			u.mode, u.current = u.back, u.saved
		}
		return false
	}

	switch k {
	case keyTab, keyEsc:
		if u.mode == modeUser {
			u.mode = modePassword
		} else if k == keyTab {
			u.mode = modeUser
		}
		u.reset()
	case keyBackspace:
		u.failed, u.message = false, ""
		if len(u.input) > 0 {
			u.input = u.input[:len(u.input)-1]
		}
	case keyClear:
		u.reset()
	case keyEnter:
		if len(u.input) == 0 {
			return false
		}
		if u.mode == modePassword {
			return true
		}
		u.setUser(string(u.input))
		u.mode = modePassword
		u.reset()
	default:
		if k > 0 && len(u.input) < 256 {
			u.failed, u.message = false, ""
			u.input = append(u.input, k)
		}
	}
	return false
}

func (u *ui) reset() {
	clear(u.input)
	u.input, u.failed, u.message = u.input[:0], false, ""
}

func run() error {
	if len(os.Args) != 2 {
		return errors.New("usage: desktop-greeter CONFIG")
	}
	raw, err := os.ReadFile(os.Args[1])
	if err != nil {
		return err
	}
	u := &ui{}
	if err := json.Unmarshal(raw, &u.cfg); err != nil {
		return err
	}
	if len(u.cfg.Sessions) == 0 || len(u.cfg.Poweroff) == 0 || len(u.cfg.Reboot) == 0 {
		return errors.New("incomplete config")
	}
	if _, err := os.Stat(os.Getenv("GREETD_SOCK")); err != nil {
		return err
	}
	u.setUser(u.cfg.DefaultUser)

	if err := os.WriteFile(u.cfg.Marker, nil, 0o600); err != nil {
		return err
	}
	restore, err := rawMode()
	if err != nil {
		return err
	}
	// Give the console back with its normal colours, empty.
	defer func() {
		os.Stdout.WriteString("\x1b]R\x1b[0m\x1b[2J\x1b[H\x1b[?25h")
		restore()
	}()

	stop := make(chan os.Signal, 1)
	signal.Notify(stop, syscall.SIGTERM, syscall.SIGHUP, syscall.SIGINT)
	resized := make(chan os.Signal, 1)
	signal.Notify(resized, syscall.SIGWINCH)

	input, closed := make(chan []byte), make(chan error, 1)
	go func() {
		for {
			buf := make([]byte, 256)
			n, err := os.Stdin.Read(buf)
			if err != nil {
				closed <- err
				return
			}
			input <- buf[:n]
		}
	}()

	// The screen mode can change while the graphics driver is still loading.
	tick := time.NewTicker(500 * time.Millisecond)
	defer tick.Stop()
	rows, cols := size()

	result := make(chan error, 1)
	u.draw()
	for {
		select {
		case <-stop:
			os.Remove(u.cfg.Marker)
			return nil
		case err := <-closed:
			// The console also goes away when greetd is being stopped, which is no failure.
			select {
			case <-stop:
				os.Remove(u.cfg.Marker)
				return nil
			case <-time.After(300 * time.Millisecond):
			}
			return err
		case <-resized:
			rows, cols = size()
		case <-tick.C:
			r, c := size()
			if r == rows && c == cols {
				continue
			}
			rows, cols = r, c
		case b := <-input:
			if u.busy {
				continue
			}
			for _, k := range parseKeys(b) {
				if u.key(k) {
					u.busy = true
					s := u.cfg.Sessions[u.current]
					go func(user, password string) { result <- login(user, password, s) }(u.user, string(u.input))
					break
				}
			}
		case err := <-result:
			u.busy = false
			if err == nil {
				os.WriteFile(u.cacheFile(u.user), []byte(u.cfg.Sessions[u.current].ID), 0o600)
				os.Remove(u.cfg.Marker)
				return nil
			}
			u.reset()
			u.failed = true
			if err != errAuth {
				u.message = err.Error()
			}
		}
		u.draw()
	}
}

func main() {
	if err := run(); err != nil {
		fmt.Fprintln(os.Stderr, "desktop-greeter:", err)
		os.Exit(1)
	}
}
