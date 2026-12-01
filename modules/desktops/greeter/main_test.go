package main

import (
	"slices"
	"testing"
)

func TestParseKeys(t *testing.T) {
	for in, want := range map[string][]rune{
		"ab\r":                {'a', 'b', keyEnter},
		"\x1b":                {keyEsc},
		"\x1b[[C":             {keyTheme},
		"\x1b[[Ax":            {'x'}, // F1 must not type anything
		"\x1b[24~":            {keyPoweroff},
		"\x1b[3~\x1b[1;5Cq":   {'q'},
		"\x1b[A\x1b[B":        {keyUp, keyDown},
		"\x7f\t\x15":          {keyBackspace, keyTab, keyClear},
		"é\x01\xff":           {'é'},
		"\x1b[":               nil,
		"\x1bO":               nil,
	} {
		if got := parseKeys([]byte(in)); !slices.Equal(got, want) {
			t.Errorf("%q: got %v, want %v", in, got, want)
		}
	}
}

func typeIn(u *ui, s string) (submit bool) {
	for _, k := range parseKeys([]byte(s)) {
		submit = u.key(k)
	}
	return submit
}

func TestFlow(t *testing.T) {
	u := &ui{cfg: config{DefaultUser: "arihant", CacheDir: t.TempDir(),
		Sessions: []session{{ID: "minimal"}, {ID: "rice"}}}}
	u.setUser("arihant")

	if typeIn(u, "\r") {
		t.Error("empty password submitted")
	}
	if typeIn(u, "pw"); !typeIn(u, "\r") || string(u.input) != "pw" {
		t.Error("password not submitted")
	}
	u.reset()
	u.failed = true
	if typeIn(u, "x"); u.failed {
		t.Error("outline still red after typing")
	}
	if typeIn(u, "\tbob\r"); u.user != "bob" || u.mode != modePassword || len(u.input) != 0 {
		t.Errorf("user switch: %+v", u)
	}
	if typeIn(u, "\tx\x1b"); u.user != "bob" {
		t.Error("cancelled user switch changed the user")
	}
	if typeIn(u, "\x1b[[C\x1b[B"); u.current != 1 {
		t.Error("theme not previewed")
	}
	if typeIn(u, "\x1b"); u.current != 0 || u.mode != modePassword {
		t.Error("theme not reverted")
	}
	if typeIn(u, "\x1b[[C\x1b[B\r"); u.current != 1 || u.mode != modePassword {
		t.Error("theme not selected")
	}
}
