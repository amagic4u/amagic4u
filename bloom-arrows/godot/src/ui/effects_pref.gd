class_name EffectsPref
extends RefCounted
## "화면 효과 줄이기" as a global switch, so the always-moving scenery (backdrop petals and clouds, the gardener's bob,
## the garden's swaying flowers) can follow it without every node holding the profile. MetaService keeps it in sync.

static var reduced := false
