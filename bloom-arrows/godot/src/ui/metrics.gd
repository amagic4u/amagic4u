class_name Metrics
extends RefCounted
## Spacing and size tokens, in logical px of the 720-wide content column. Use these instead of ad-hoc numbers so gaps
## stay consistent and one edit re-tunes every screen. (Popup geometry lives in PopupStyle, HUD geometry in HudLayout.)

const GAP_XS := 8.0     # icon <-> text, tight pairs
const GAP_S := 16.0     # between related controls (button rows, label stacks)
const GAP_M := 24.0     # between groups; also the minimum distance to the column edge
const GAP_L := 32.0     # between sections
const GAP_XL := 48.0    # around hero elements

const EDGE := 24.0      # screen-edge margin for top bars and bottom buttons
const TOUCH_MIN := 76.0 # smallest tappable control side (about 48 dp on a 360 dp wide phone)

const FONT_TITLE := 40
const FONT_BODY := 30
const FONT_SMALL := 24  # never go below this for text the player must read
const FONT_MIN_FIT := 20 # shrink-to-fit floor for long translations (UIKit.fit)
