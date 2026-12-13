extends RefCounted

const TOOLS := [
    preload("res://reconstruction/devices/platform.gd"),
    preload("res://reconstruction/devices/cooling.gd"),
    preload("res://reconstruction/devices/parlour.gd"),
    preload("res://reconstruction/devices/fragments.gd"),
    preload("res://reconstruction/devices/archive.gd"),
    preload("res://reconstruction/devices/press.gd"),
    preload("res://reconstruction/devices/canal.gd"),
    preload("res://reconstruction/devices/otto.gd"),
    preload("res://reconstruction/devices/tower.gd")
]
const Logbook = preload("res://reconstruction/log.gd")


static func file(index:int) -> Resource:
    return load("res://reconstruction/files/"+Logbook.PAGES[index]+".tres")


static func instrument(index:int, slot:int, saved:Dictionary={}):
    var device = TOOLS[index].new()
    device.open(slot,file(index),saved)
    return device
