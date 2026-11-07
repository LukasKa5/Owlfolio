"""The scripts of the short ads in Marketing/Ads/Videos, in English and German. Each line is (scene, English, German),
and each language is either one string, or (what the voice says, what the captions show) when they differ, like
numbers. Read by ad_voices.py, which records the voices, and ad_videos.py, which films the ads around them.

Scenes: chart-miss, chart-missed (the stock you didn't buy runs away), night (a phone lighting a dark room at 3 AM),
sleep (Dippy asleep under the moon), drop (a red market day), clip:<name> (real app footage from
Scripts/record_preview.sh), watch, mac, desk (iPhone Duo on a desk), and end.
"""

MUSIC = {
    # Mixkit Stock Music Free License (https://mixkit.co/license/#musicFree): free for commercial use, no attribution.
    738: ("Hip Hop 02", "Lily J"),
    282: ("Sweet September", "Arulo"),
    1168: ("Coffee or Tea", "Michael Ramir C."),
    175: ("Digital Clouds", "Alejandro Magaña (A. M.)"),
}

ADS = {
    "too-late": {
        "music": 738,
        "end": ("Buy the dip. With a plan.", "Kauf den Dip. Mit Plan."),
        "lines": [
            ("chart-miss", ("You wanted Nvidia at one hundred and ten dollars.", "You wanted Nvidia at $110."),
             ("Du wolltest En-Vidia bei hundertzehn Dollar kaufen.", "Du wolltest Nvidia bei 110 $ kaufen.")),
            ("chart-missed", ("Then work happened. Now it's one thirty.", "Then work happened. Now it's $130."),
             ("Dann kam die Arbeit dazwischen. Jetzt steht sie bei hundertdreißig.", "Dann kam die Arbeit dazwischen. Jetzt steht sie bei 130.")),
            ("clip:zone", "So set the price you'd actually buy at.",
             "Also leg fest, zu welchem Preis du wirklich kaufen würdest."),
            ("sleep", "Close the app. Dippy watches it, day and night.",
             ("Leg das Handy weg. Dippie passt auf, Tag und Nacht.", "Leg das Handy weg. Dippy passt auf, Tag und Nacht.")),
            ("clip:alert", "And the moment it gets there, you'll know.",
             "Und sobald der Kurs da ist, weißt du es."),
        ],
    },
    "3am": {
        "music": 282,
        "end": ("Sleep. Dippy's on watch.", "Schlaf. Dippy hält Wache."),
        "lines": [
            ("night", ("It's three A M. You're refreshing a stock chart.", "It's 3 AM. You're refreshing a stock chart."),
             ("Drei Uhr nachts. Du aktualisierst schon wieder den Aktienkurs.", "3 Uhr nachts. Du aktualisierst schon wieder den Aktienkurs.")),
            ("night", "Again.", "Zum fünften Mal heute Nacht."),
            ("clip:zone", "Here's a better plan. Set the price you'd happily buy at.",
             "Es geht auch entspannter. Leg fest, wo du gerne kaufen würdest."),
            ("clip:odds", "See your real odds of getting it.",
             "Sieh, wie wahrscheinlich es ist, dass du den Preis bekommst."),
            ("sleep", "Then go to sleep.", "Und dann geh in Ruhe schlafen."),
            ("clip:alert", "When the price drops, Dippy wakes you up. Not before.",
             ("Erst wenn der Kurs fällt, weckt Dippie dich auf.", "Erst wenn der Kurs fällt, weckt Dippy dich auf.")),
        ],
    },
    "savings-plan": {
        "music": 1168,
        "end": ("Buy the dip. With a plan.", "Kauf den Dip. Mit Plan."),
        "lines": [
            ("clip:home", "Your monthly investing runs on autopilot.",
             "Dein Sparplan läuft jeden Monat automatisch."),
            ("drop", ("But what do you do when the market drops fifteen percent?", "But what do you do when the market drops 15%?"),
             ("Aber was machst du, wenn der Markt fünfzehn Prozent fällt?", "Aber was machst du, wenn der Markt 15 % fällt?")),
            ("drop", "Panic? Or buy more?", "Panik? Oder nachkaufen?"),
            ("clip:zone", "With Dipwise, you decide before it happens.",
             ("Mit Dip-Weis entscheidest du, bevor es passiert.", "Mit Dipwise entscheidest du, bevor es passiert.")),
            ("clip:smart", "Pick the dips worth buying, in plain words.",
             "Wähl aus, welche Rücksetzer sich lohnen. In klaren Worten."),
            ("clip:alert", "And Dippy tells you the moment it's time.",
             ("Und Dippie meldet sich, sobald es so weit ist.", "Und Dippy meldet sich, sobald es so weit ist.")),
            ("clip:widgets", "No account. No ads. Works with any broker.",
             "Ohne Konto. Ohne Werbung. Mit jedem Broker."),
        ],
    },
    "everywhere": {
        "music": 175,
        "end": ("One calm owl. Every device.", "Eine Eule. Jedes Gerät."),
        "lines": [
            ("clip:widgets", "Your stocks, right where you already look.",
             "Deine Aktien, genau da, wo du sowieso hinschaust."),
            ("clip:alert", "Your Lock Screen.", "Auf dem Sperrbildschirm."),
            ("watch", "Your wrist.", "Am Handgelenk."),
            ("mac", "The menu bar on your Mac.", "In der Menüleiste deines Macs."),
            ("desk", "And on iPhone Duo, your desk.", "Und auf dem iPhone Duo: dein Schreibtisch."),
            ("clip:flock", "Plus what every other investor is planning.",
             "Und dazu, was die anderen Anleger gerade planen."),
        ],
    },
}

END_CARD = {
    "en": ("Free on the App Store", "No login. No ads. Not investment advice."),
    "de": ("Gratis im App Store", "Ohne Konto. Ohne Werbung. Keine Anlageberatung."),
}


def spoken(text):
    return text[0] if isinstance(text, tuple) else text


def shown(text):
    return text[1] if isinstance(text, tuple) else text


def line_text(line, language):
    return line[1] if language == "en" else line[2]
