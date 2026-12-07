#!/usr/bin/env bash

hyprctl eval 'hl.dispatch(hl.dsp.window.float())
hl.dispatch(hl.dsp.window.resize({ x = 1111, y = 700 }))
hl.dispatch(hl.dsp.window.center())' >/dev/null
