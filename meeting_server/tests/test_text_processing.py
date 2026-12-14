from text_processing import format_segments, extract_minutes, rule_cleanup


def test_paragraphs_and_raw_text_preserve_facts():
    segments = [
        {'start': 0, 'end': 1, 'text': '  Төсвийг 15 сая төгрөгөөр баталлаа.  '},
        {'start': 5, 'end': 6, 'text': '  Тайланг мягмар гарагт бэлтгэнэ.'},
    ]
    raw, clean = format_segments(segments)
    assert '15 сая' in raw
    assert '15 сая' in clean
    assert '\n\n' in clean
    assert 'мягмар гарагт' in clean


def test_minutes_do_not_invent_actions_or_people():
    result = extract_minutes('Сайн байна уу. Бид танилцуулга сонслоо.')
    assert 'Дурдаагүй' in result
    assert 'Хийх ажил' in result
    assert 'Гарсан шийдвэр' in result
    assert 'Бат' not in result


def test_rules_return_warning():
    clean, minutes, warning = rule_cleanup([{'start': 0, 'end': 2, 'text': 'Төсөв баталлаа.'}])
    assert clean
    assert minutes
    assert 'эх бичлэгтэй' in warning
