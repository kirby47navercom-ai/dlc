extends "res://tests/front_end.gd"
## Choose the other language with real menu inputs, keep the current line,
## restore controls and load a Korean checkpoint using the English interface.
const Words := preload("res://interface/language/lexicon.gd")


func photo(label: String) -> void:
    await frames(20)
    if evidence_dir.is_empty():
        return
    await RenderingServer.frame_post_draw
    check(root.get_texture().get_image().save_png(evidence_dir.path_join("language_"+label+".png"))==OK,label)
    shots += 1


func play() -> void:
    if DirAccess.make_dir_absolute(folder) != OK:
        quit(1)
        return
    await boot()
    check(prefs.values.locale == 0 and prefs.values.type_size == 0,"Korean defaults")
    await choose("Options")
    await click(menu.options.get_node("Tabs/Keys"))
    await photo("01_keys")
    await tap(KEY_TAB)
    var language: Control = menu.options.get_node("Reading/locale")
    check(language.has_focus(),"reading settings focus")
    await photo("02_preview")
    await tap(KEY_RIGHT)
    check(prefs.values.locale == 1 and TranslationServer.get_locale()=="en" and language.has_focus(),"switch live")
    await tap(KEY_DOWN)
    await tap(KEY_RIGHT)
    await tap(KEY_RIGHT)
    check(prefs.values.type_size == 2, "largest")
    await photo("03_english")
    for category in ["Screen","Sound","Play","Keys"]:
        await click(menu.options.get_node("Tabs/"+category))
        if category=="Screen":
            var rate: Button = menu.options.get_node("Display/frame_limit")
            rate.grab_focus()
            check(tr(rate.caption)=="FPS Limit" and tr(rate.get_node("Value").text)=="Default",
                    "translated frame cap and default")
            await tap(KEY_RIGHT)
            await tap(KEY_RIGHT)
            check(rate.get_node("Value").text=="60 FPS","frame cap units")
        await photo("03_"+category.to_lower())
        if category=="Screen":
            await tap(KEY_LEFT)
            await tap(KEY_LEFT)
    for page in [1,2]:
        await tap(KEY_PAGEDOWN)
        check(menu.options.bindings.page == page, "English shortcuts page "+str(page+1))
        await photo("03_keys_"+str(page+1))
    await tap(KEY_ENTER)
    check(menu.options.bindings.target != KEY_NONE, "English rebinding capture")
    await photo("03_capture")
    await tap(KEY_ESCAPE)
    check(menu.options.bindings.target == KEY_NONE and menu.options.visible,"cancel binding in English")
    await click(menu.options.get_node("Defaults"))
    check(menu.dialog.visible,"English reset prompt")
    await photo("03_reset")
    await tap(KEY_ESCAPE)
    await tap(KEY_ESCAPE)
    check(menu.items.get_node("Load").disabled and not menu.game, "preferences are not a save")
    await photo("04_title")
    await choose("Controls")
    for i in 5:
        await photo("05_guide_%d"%i)
        await tap(KEY_TAB)
    await tap(KEY_ESCAPE)
    await choose("New")
    await frames(24)
    sync_game()
    var body: RichTextLabel = game.hud.get_node("Screen/Talk/Body")
    var raw: String = game.hud._spoken
    var english: String = Words.STORY.lines["First.opening.0"][1]
    check(body.get_theme_font_size("normal_font_size") == 35 and body.get_parsed_text().replace("\n"," ") == english,
            "English first line")
    await photo("06_intro")
    await tap(KEY_F10)
    await choose("Options")
    await click(menu.options.get_node("Tabs/Reading"))
    await tap(KEY_LEFT)
    await tap(KEY_ESCAPE)
    await tap(KEY_ESCAPE)
    check(game.hud._spoken == raw and body.get_parsed_text().replace("\n"," ") == raw and game.hud._line_number == 1,
            "switch mid-sentence without advancing")
    await photo("07_korean")
    await finish_lines()
    await frames(18)
    await tap(KEY_F5)
    await wait_for_quick()
    var quick: String = menu.journal.path(Journal.QUICK)
    var signature := FileAccess.get_sha256(quick)
    await tap(KEY_F10)
    await choose("Options")
    await click(menu.options.get_node("Tabs/Reading"))
    await tap(KEY_RIGHT)
    await tap(KEY_ESCAPE)
    await photo("08_pause")
    await choose("Load")
    await photo("09_records")
    check(FileAccess.get_sha256(quick)==signature and TranslationServer.get_locale()=="en","language independent save")
    await tap(KEY_RIGHT)
    await tap(KEY_ENTER)
    await photo("10_load")
    var prompt: Label = menu.get_node("Dialog/Page/Body")
    check("Post Office Alley" in prompt.text and "autosave" in prompt.text.to_lower() and prompt.get_line_count() == 2,
            "English quickload destination and warning")
    await accept()
    await frames(20)
    sync_game()
    check(game.mode==Mode.FIELD and prefs.values.locale==1 and prefs.values.type_size==2,"load in English")
    await photo("11_field")
    await tap(KEY_F10)
    await choose("Return")
    await accept()
    await frames(25)
    app.free()
    await frames(4)
    await boot()
    check(prefs.values.locale == 1 and prefs.values.type_size == 2 and TranslationServer.get_locale()=="en",
            "language and letter size retained")
    check(menu.items.get_node("Continue").has_focus() and not menu.items.get_node("Load").disabled,
            "title resumes in saved language")
    await photo("12_return")
    print("Language menu · %d checks, %d captures, %d failures" % [checks,shots,failures])
    await close_desktop()
