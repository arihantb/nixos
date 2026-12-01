#!/usr/bin/env bash

# A desktop can set POWER_MENU_ARGS, e.g. "--no-symbols".
rofi -show p -modi "p:rofi-power-menu $POWER_MENU_ARGS"
