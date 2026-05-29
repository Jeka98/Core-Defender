class_name AudioCatalog
extends Resource

## Central registry of SFX and music streams.
## Keys are English [StringName] ids (e.g. [code]&"hero_shot"[/code]).
## Assign streams in [code]audio_catalog.tres[/code] or add new rows when expanding audio.
##
## Категории (комментарии для дизайнеров):
## Combat — выстрелы, попадания, смерть врага, крит
## Essence — подбор и магнетизм
## Core — урон ядра, низкое HP, установка модуля
## UI — кнопки, выбор карточки, волна, game over
## Music — меню, бой, победный стинг


## Combat / UI / Core / Essence — one-shot or loop SFX.
@export var sfx: Dictionary = {}

## Background tracks and stings.
@export var music: Dictionary = {}


func get_sfx(sfx_name: StringName) -> AudioStream:
	if not sfx.has(sfx_name):
		return null
	var stream: Variant = sfx[sfx_name]
	return stream as AudioStream


func get_music(track_name: StringName) -> AudioStream:
	if not music.has(track_name):
		return null
	var stream: Variant = music[track_name]
	return stream as AudioStream


func has_sfx(sfx_name: StringName) -> bool:
	return sfx.has(sfx_name) and sfx[sfx_name] is AudioStream


func has_music(track_name: StringName) -> bool:
	return music.has(track_name) and music[track_name] is AudioStream
