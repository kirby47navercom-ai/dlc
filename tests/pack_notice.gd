extends SceneTree
## Run outside the project with --main-pack. Verify the shipping data before writing notices.


func _initialize() -> void:
    var profile := OS.get_environment("APPDATA").replace("\\","/").path_join("Godot/app_userdata/dlc")
    if OS.get_user_data_dir().replace("\\","/").simplify_path() != profile.simplify_path():
        push_error("Expected an isolated user directory")
        quit(1)
        return
    if ProjectSettings.get_setting("application/run/main_scene") != "res://scenes/application.tscn" \
            or not ResourceLoader.exists("res://scenes/application.tscn") \
            or not ResourceLoader.exists("res://scenes/main.tscn") or DirAccess.dir_exists_absolute("res://tests") \
            or DirAccess.dir_exists_absolute("res://docs") or ResourceLoader.exists("res://city/book/test_book.gd"):
        push_error("Wrong pack or test resources leaked into export")
        quit(1)
        return
    # The editor keeps these old sheets. Only the current SD animations,
    # portraits and interactive workbench belong in the Windows package.
    for unused in ["growth/world/locals.png","growth/ui/crest.svg","growth/ui/handle.svg",
            "growth/ui/clamp.svg","art/city/townsfolk.png","art/city/gestures.png"]:
        if ResourceLoader.exists("res://" + unused):
            push_error("Unused art in Windows pack: " + unused)
            quit(1)
            return
    for kind in ["gesture","person"]:
        for index in range(1,7):
            var atlas := "res://art/city/%s%d.tres" % [kind,index]
            if ResourceLoader.exists(atlas):
                push_error("Atlas for an excluded sheet in Windows pack: " + atlas)
                quit(1)
                return
    var path := OS.get_cmdline_user_args()[0]
    var file := FileAccess.open(path, FileAccess.WRITE)
    if not file:
        quit(1)
        return
    file.store_line(Engine.get_license_text())
    file.store_line("\nThird-party components")
    for item in Engine.get_copyright_info():
        file.store_line("\n" + item.name)
        for part in item.parts:
            for holder in part.copyright:
                file.store_line("Copyright " + str(holder))
            file.store_line("License  " + part.license)
    var licenses := Engine.get_license_info()
    for key in licenses:
        file.store_line("\n" + str(key) + "\n")
        file.store_line(str(licenses[key]))
    file.close()
    print("PASS isolated Windows pack")
    quit()
