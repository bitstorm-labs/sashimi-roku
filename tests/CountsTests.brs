' Counts and the sentences around them, as each language shows them: run by
' tests/run.js once per device locale with the staged locale/ folder, so 1
' (and 0 where it can be shown) takes the language's own form. Every line is
' what a screen puts up, not a bare tr().

sub main()
    t = { passed: 0, failed: 0 }
    loc = CreateObject("roDeviceInfo").GetCurrentLocale()
    dot = " " + Chr(183) + " "

    ' want: in the order of the list below.
    want = {
        en_US: [
            "1 new", "3 new", "1m left", "5m left", "1s left", "9s left"
            "L  " + Chr(8226) + "  1 new"
            "1 title" + dot + "1 new since you last looked"
            "0 titles", "0 titles added", "Scheduled" + dot + "0 dayparts" + dot + "0 titles added", "Request 0 seasons"
            "1 request" + dot + "1 pending" + dot + "1 processing" + dot + "1 available"
            "0 requests" + dot + "0 pending" + dot + "0 processing" + dot + "0 available"
            "2 requests" + dot + "2 pending" + dot + "2 processing" + dot + "2 available"
            "You've used your only movie request", "You've used your only season request"
            "1 result for ""Dune""", "2 results for ""Dune""", "1 not in your library · from Seerr", "2 not in your library · from Seerr"
            "1 streaming, 1 converting", "2 streaming, 0 converting"
            "Message to viewer", "Message to Marge"
            "Checking your server…", "Couldn't check your server", "Couldn't reach your server"
            "0 of 0 found on your server", "0 of 0 detected on your server"
            "5 of 12 titles", "1 of 12 titles", "0 of 12 titles", "1 of 1 title"
        ]
        de_DE: [
            "1 neu", "3 neu", "noch 1 Min.", "noch 5 Min.", "noch 1 Sek.", "noch 9 Sek."
            "L  " + Chr(8226) + "  1 neu"
            "1 Titel" + dot + "1 neu seit deinem letzten Besuch"
            "0 Titel", "0 Titel hinzugefügt", "Geplant" + dot + "0 Tageszeiten" + dot + "0 Titel hinzugefügt", "0 Staffeln anfragen"
            "1 Anfrage" + dot + "1 ausstehend" + dot + "1 wird verarbeitet" + dot + "1 verfügbar"
            "0 Anfragen" + dot + "0 ausstehend" + dot + "0 werden verarbeitet" + dot + "0 verfügbar"
            "2 Anfragen" + dot + "2 ausstehend" + dot + "2 werden verarbeitet" + dot + "2 verfügbar"
            "Du hast deine einzige Filmanfrage verbraucht", "Du hast deine einzige Staffelanfrage verbraucht"
            "1 Ergebnis für „Dune“", "2 Ergebnisse für „Dune“", "1 nicht in deiner Mediathek · von Seerr", "2 nicht in deiner Mediathek · von Seerr"
            "1 streamt, 1 wird konvertiert", "2 streamen, 0 werden konvertiert"
            "Nachricht an den Zuschauer", "Nachricht an Marge"
            "Dein Server wird geprüft…", "Dein Server konnte nicht geprüft werden", "Dein Server ist nicht erreichbar"
            "0 von 0 auf deinem Server gefunden", "0 von 0 auf deinem Server erkannt"
            "5 von 12 Titeln", "1 von 12 Titeln", "0 von 12 Titeln", "1 von 1 Titel"
        ]
        es_ES: [
            "1 nuevo", "3 nuevos", "Queda 1m", "Quedan 5m", "Queda 1s", "Quedan 9s"
            "L  " + Chr(8226) + "  1 nuevo"
            "1 título" + dot + "1 nuevo desde tu última visita"
            "0 títulos", "0 títulos añadidos", "Programado" + dot + "0 franjas del día" + dot + "0 títulos añadidos", "Solicitar 0 temporadas"
            "1 solicitud" + dot + "1 pendiente" + dot + "1 en proceso" + dot + "1 disponible"
            "0 solicitudes" + dot + "0 pendientes" + dot + "0 en proceso" + dot + "0 disponibles"
            "2 solicitudes" + dot + "2 pendientes" + dot + "2 en proceso" + dot + "2 disponibles"
            "Has usado tu única solicitud de película", "Has usado tu única solicitud de temporada"
            "1 resultado para “Dune”", "2 resultados para “Dune”", "1 no está en tu biblioteca · de Seerr", "2 no están en tu biblioteca · de Seerr"
            "1 reproduciendo, 1 convirtiéndose", "2 reproduciendo, 0 convirtiéndose"
            "Mensaje para el espectador", "Mensaje para Marge"
            "Comprobando tu servidor…", "No se pudo comprobar tu servidor", "No se pudo conectar con tu servidor"
            "0 de 0 encontrados en tu servidor", "0 de 0 detectados en tu servidor"
            "5 de 12 títulos", "1 de 12 títulos", "0 de 12 títulos", "1 de 1 título"
        ]
        fr_CA: [
            "1 nouveau", "3 nouveaux", "1m restante", "5m restantes", "1s restante", "9s restantes"
            "L  " + Chr(8226) + "  1 nouveau"
            "1 titre" + dot + "1 nouveau depuis votre dernière visite"
            "0 titre", "0 titre ajouté", "Programmée" + dot + "0 période de la journée" + dot + "0 titre ajouté", "Demander 0 saison"
            "1 demande" + dot + "1 en attente" + dot + "1 en traitement" + dot + "1 disponible"
            "0 demande" + dot + "0 en attente" + dot + "0 en traitement" + dot + "0 disponible"
            "2 demandes" + dot + "2 en attente" + dot + "2 en traitement" + dot + "2 disponibles"
            "Vous avez utilisé votre unique demande de film", "Vous avez utilisé votre unique demande de saison"
            "1 résultat pour « Dune »", "2 résultats pour « Dune »", "1 pas dans votre bibliothèque · de Seerr", "2 pas dans votre bibliothèque · de Seerr"
            "1 en lecture, 1 en conversion", "2 en lecture, 0 en conversion"
            "Message au spectateur", "Message à Marge"
            "Vérification de votre serveur…", "Impossible de vérifier votre serveur", "Impossible de joindre votre serveur"
            "0 sur 0 trouvés sur votre serveur", "0 sur 0 détectés sur votre serveur"
            "5 sur 12 titres", "1 sur 12 titres", "0 sur 12 titres", "1 sur 1 titre"
        ]
        pt_BR: [
            "1 novo", "3 novos", "1m restante", "5m restantes", "1s restante", "9s restantes"
            "L  " + Chr(8226) + "  1 novo"
            "1 título" + dot + "1 novo desde a última visita"
            "0 título", "0 título adicionado", "Programado" + dot + "0 faixa do dia" + dot + "0 título adicionado", "Solicitar 0 temporada"
            "1 solicitação" + dot + "1 pendente" + dot + "1 processando" + dot + "1 disponível"
            "0 solicitação" + dot + "0 pendente" + dot + "0 processando" + dot + "0 disponível"
            "2 solicitações" + dot + "2 pendentes" + dot + "2 processando" + dot + "2 disponíveis"
            "Você usou sua única solicitação de filme", "Você usou sua única solicitação de temporada"
            "1 resultado para “Dune”", "2 resultados para “Dune”", "1 não está na sua biblioteca · de Seerr", "2 não estão na sua biblioteca · de Seerr"
            "1 transmitindo, 1 convertendo", "2 transmitindo, 0 convertendo"
            "Mensagem para o espectador", "Mensagem para Marge"
            "Verificando seu servidor…", "Não foi possível verificar seu servidor", "Não foi possível acessar seu servidor"
            "0 de 0 encontrados no seu servidor", "0 de 0 detectados no seu servidor"
            "5 de 12 títulos", "1 de 12 títulos", "0 de 12 títulos", "1 de 1 título"
        ]
    }[loc]
    if want = invalid
        eq(t, "a locale this suite knows", loc, "en_US")
        return
    end if

    one = { limit: 1, used: 1, remaining: 0, restricted: true }
    got = [
        I18n_newCount(1), I18n_newCount(3), I18n_minutesLeft(1), I18n_minutesLeft(5), I18n_secondsLeft(1), I18n_secondsLeft(9)
        ListsModel_rowTitleWithNew("L", 1)
        ListsModel_detailLine(false, true, true, 1, 1)
        ListsModel_titles(0), ChannelManagement_managementSummary({}), ChannelManagement_managementSummary({ IsScheduled: true }), SeerrSeasons_buttonTitle({ seasons: [], selected: {}, partial: true })
        Seerr_countSummary({ total: 1, pending: 1, processing: 1, available: 1 })
        Seerr_countSummary({ total: 0, pending: 0, processing: 0, available: 0 })
        Seerr_countSummary({ total: 2, pending: 2, processing: 2, available: 2 })
        Seerr_quotaSummary({ movie: one }, "movie"), Seerr_quotaSummary({ tv: one }, "tv")
        SearchServers_resultsLine(1, "Dune"), SearchServers_resultsLine(2, "Dune"), SearchServers_notInLibraryLine(1, "Seerr"), SearchServers_notInLibraryLine(2, "Seerr")
        AdminDash_countTexts({ streaming: 1, converting: 1 }).Join(", "), AdminDash_countTexts({ streaming: 2, converting: 0 }).Join(", ")
        AdminDash_messageTitle({ UserName: "" }), AdminDash_messageTitle({ UserName: "Marge" })
        ServerPlugins_subtitle({ loading: true }), ServerPlugins_subtitle({ failed: true }), ServerPlugins_errorTitle()
        ServerPlugins_summaryText(true, "", []), ServerPlugins_summaryText(false, "", [])
        Watchlist_shownLine(5, 12), Watchlist_shownLine(1, 12), Watchlist_shownLine(0, 12), Watchlist_shownLine(1, 1)
    ]
    eq(t, "as many as expected", got.count(), want.count())
    for i = 0 to want.count() - 1
        eq(t, "line " + i.ToStr(), got[i], want[i])
    end for
    ' The Watchlist's card says it like any other list's.
    eq(t, "empty Watchlist card", Watchlist_cardMeta(0), ListsModel_cardMeta(true, false, "", 0))

    print "["; loc; "] passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    if type(actual) = type(expected) and actual = expected
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected '"; expected; "' got '"; actual; "'"
    end if
end sub
