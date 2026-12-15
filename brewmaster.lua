-- brewmaster.lua — скрипт для Brewmaster (Umbrella Lua API v2.0). Версия 1.19.
-- Положить в %cheat_dir%/scripts. Меню: General → Main → Brewmaster.
--
-- Что умеет:
--   1. Комбо по зажатой клавише: Blink → предметы-дизейблы → Cinder Brew → Thunder Clap → остальные предметы → атака.
--   2. Контроль брюлингов (Primal Split и компаньон):
--        Earth — Hurl Boulder сам сбивает канальные способности и TP врагов, плюс стан цели комбо;
--        Storm — Dispel Magic сам снимает положительные эффекты с врагов (Ghost и др.), Cyclone, Wind Walk;
--        Fire  — Fire Pull тянет цель: под свою башню / к союзнику / прочь от её команды / к курсору;
--        все брюлинги атакуют цель. (Void-брюлинга в текущих данных игры нет: у юнита npc_dota_brewmaster_void_* не
--        осталось способностей, а у Primal Split — трёх брюлингов; пункты меню про него убраны в версии 1.13.)
--   3. Авто-стойки Drunken Brawler: по герою применили способность → Earth (главный приоритет),
--      на герое эффект Bloodthorn → Earth, герой атакует → Fire, героя атакуют → Storm, бежит и не бьёт → Storm.
--      Дуэль (атакует и его атакуют): шанс атакующего пробить уклонение не ниже порога (по умолчанию 50%) → Earth,
--      иначе → Storm. MKB 80%, Javelin/Mjollnir/Maelstrom по 25%. Всё настраивается.
--   4. Оверлей: радиус Thunder Clap, текущая стойка, таймер Primal Split, маркер цели.
--   4а. Linken's Sphere: сначала сбить защиту дешёвым направленным предметом из списка, потом дизейблы.
--   4б. Thunder Clap по нескольким целям: ждать N героев в радиусе, подшагивать к центру группы;
--       отдельная клавиша «только Clap» и авто-Clap без клавиши.
--   4в. Аварийный Primal Split: мало HP под уроном, большой урон за секунду, летящий снаряд способности.
--   4г. Микроконтроль брюлингов: фокус по самому слабому врагу; Storm держит дистанцию; брюлинг с малым HP
--       отходит (Storm — через Wind Walk); по Storm/Fire/Void стреляет вражеская башня — переагр на Earth или
--       союзных крипов (на выбор: переагр / переагр, иначе выход из радиуса / выход из радиуса), Earth остаётся.
--   4д. Камень про запас: Earth не тратит Hurl Boulder на стан цели, пока рядом враг с готовым TP и малым HP;
--       Cyclone — второй способ сбить канал/TP, когда камень недоступен.
--   4е. Функции по образцу встроенного скрипта чита (Heroes → Brewmaster), версия 1.4. Сам встроенный скрипт
--       недоступен: взяты только пункты его меню и списки из gui.json чита, поведение написано заново.
--       * кулдауны способностей брюлингов иконками у каждого брюлинга;
--       * стойка при телепорте;
--       * модуль побега: по клавише-переключателю выбранные брюлинги уходят от врагов;
--       * клавиши способностей брюлингов: Hurl Boulder, Dispel Magic, Cyclone, Wind Walk;
--       * Storm снимает Dispel Magic дебаффы с союзников;
--       * килл-стил Thunder Clap;
--       * предметы: Satanic, Bloodstone, Soul Ring (по порогам HP), Mjollnir, Manta, Phase Boots, Ethereal Blade,
--         Fallen Sky, Skypiercer, Blood Grenade, Bloodslinger, Meteor Hammer, Starforge и нейтральные;
--       * командные предметы (Mekansm, Guardian Greaves, Pipe, Crimson Guard, Boots of Bearing, Drum), когда рядом
--         нужное число союзников;
--       * условия: в невидимости только атаковать; Orchid/Bloodthorn по оглушённой цели; дистанция блинка.
--       Каждый из новых модулей при первой же ошибке отключается сам (ошибка уходит в debug.log чита), остальной
--       скрипт продолжает работать.
--   4ж. Версия 1.5: меню пересобрано по образцу встроенного — три вкладки (Main Settings, Primal Split, Drunken
--       Brawler), иконки способностей и предметов, списки с картинками, второстепенные настройки под шестерёнками.
--       Пути виджетов изменились, поэтому сохранённые настройки версий 1.3–1.4 не подхватываются.
--       Журнал приказов (Enabled → шестерёнка → Log orders): на каждый приказ в консоль чита пишется строка
--       «[BREW] <модуль>, <время>». Неназначенный бинд больше не может считаться зажатым. Килл-стил по умолчанию
--       выключен — у чита есть свой общий Kill Stealer.
--   4з. Версия 1.6: при выключенном «Enabled» всё меню гаснет (остаются сам переключатель и настройки скрипта под
--       его шестерёнкой). Колбэки больше не падают на объектах, которые API не принимает (OnNpcSpawned в игре
--       получал «arg is not a NPC»). Журнал приказов пишется через Log.Write — он доходит до debug.log чита.
--   4и. Версия 1.7: у каждой способности, которую скрипт нажимает сам, есть переключатель, и он виден прямо на
--       панели способностей игры — метка ВКЛ/ВЫКЛ над значком, клик по метке переключает:
--       * Thunder Clap, Cinder Brew, Primal Split — участие в комбо (список «Abilities»);
--       * Drunken Brawler — автопереключение стоек (тот же переключатель, что «Auto stance» в меню);
--       * Hurl Boulder, Dispel Magic, Cyclone, Wind Walk, Astral Pulse — применяет ли их брюлинг сам (комбо,
--         авто-реакции, отход; новый список «Used abilities»); Fire Pull — его список направления (Off = выкл).
--       Клавиши способностей брюлингов и клавиша «только Clap» от переключателей не зависят — это прямой приказ.
--       Авто-Clap, добивание и аварийный Primal Split остаются отдельными настройками «Auto Usage».
--       Если панель HUD не нашлась или способности на ней не удалось сопоставить, те же метки рисуются отдельной
--       полосой значков (её можно выбрать и вручную). Что именно нашлось, пишется в журнал: «[BREW] panel: ...».
--   4к. Версия 1.8: источник приказа на экране (Drawing → Order source). Вверху экрана 4 секунды видно, какой
--       модуль скрипта отдал последний приказ («Скрипт: комбо (клавиша зажата)»), и отдельной строкой — приказ,
--       который отдал не скрипт: вручную, другим скриптом (с его подписью) или встроенным модулем чита. Герой
--       действует, а строки «Скрипт: …» нет — значит, это не этот скрипт. Чужие применения способностей и приказы
--       с чужой подписью пишутся и в журнал: «[BREW] other order: ...».
--   4л. Версия 1.9: порядок и условия комбо. Список «Combo order» (Hero Settings) — шаги комбо: Blink, предметы
--       «дизейблы и баффы», Cinder Brew, Thunder Clap, остальные предметы, Primal Split. Шаги перетаскиваются:
--       чем выше шаг, тем раньше он применяется; галочка — участвует ли шаг (она же — метка на панели
--       способностей). Каждый тик выполняется первый по порядку шаг, которому есть что делать; атака — всегда
--       последней. Для Primal Split появились условия (шестерёнка «Primal Split in combo»): дистанция до цели,
--       число вражеских героев рядом, HP цели, своё HP и «ждать способности, стоящие выше по списку».
--       Список «Abilities» и переключатель «Blink to target» заменены этим списком — их сохранённые значения не
--       подхватываются. Смена порядка пишется в журнал («[BREW] combo order: ...») и 4 секунды видна на экране.
--   4м. Версия 1.10: Hit & Run в комбо (Hero Settings → Hit & Run). Между ударом и следующей атакой герой делает
--       шаг — к цели (подходит на «запас дальности» внутрь радиуса атаки) или к курсору, — а к моменту, когда
--       атака снова готова, получает приказ атаки. Начало замаха берётся из события анимации (OnUnitAnimation),
--       запасной способ — смена активности героя на атаку (NPC.GetActivity); момент удара — поле castpoint события,
--       а без него — расчёт с запасом по данным игры. Пока начало замаха неизвестно, шагов нет: действует прежнее
--       правило приказа атаки. Если герой обезоружен или цель нельзя атаковать, вместо приказа атаки он идёт за
--       целью, к курсору или стоит (на выбор). Пункты меню — по образцу встроенного скрипта чита (Hit & Run:
--       Move Style, Keep Distance, Minimal Distance to Move, Cant Attack), поведение написано заново.
--       В журнале: «[BREW] hit&run swing: ...» (откуда взят замах и момент удара) и «[BREW] hero animation: ...»
--       (первая анимация героя каждого вида — что именно присылает чит).
--   4н. Версия 1.11:
--       * быстрое переключение стоек: порядок стоек скрипт узнаёт по первым переключениям в матче, и когда до
--         нужной стойки два нажатия, отдаёт оба сразу (если спам-фильтр чита пропускает один приказ за тик —
--         второе нажатие уходит следующим тиком); нажатие стойки больше не ждёт общую паузу между приказами;
--         угрозы опрашиваются 20 раз в секунду вместо 10. Выключается переключателем «Fast stance switch»;
--       * клавиша «Auto stance: toggle key» включает и выключает авто-стойку (то же, что метка над способностью);
--       * Cyclone не поднимает героя, которого бьют Brewmaster или брюлинги (цель скрипта и цели приказов атаки
--         за последние 3 с): в комбо — другого врага, а сбивать каст такому герою — по настройке «Storm: Cyclone
--         on the attacked hero» (никогда / только TP / TP и канальные; по умолчанию только TP);
--       * Storm сам применяет Dispel Magic по вражеским призванным существам (по данным игры — 1000 урона по
--         ним, кулдаун 4 с). Призванных в API отличить нечем, поэтому список семейств взят из npc_units.json;
--       * Primal Split ради сбития TP (Auto Usage): враг начал телепорт — скрипт считает, успеют ли брюлинги
--         появиться и сбить его камнем Earth или Cyclone Storm до конца телепорта, и только тогда жмёт ульту.
--         После своего Primal Split брюлингов ищет 10 раз в секунду, а не раз в секунду.
--   4о. Версия 1.12: Linken's Sphere и брюлинги («Brewlings: Linken's Sphere» на вкладке Primal Split). По умолчанию
--       Storm кидает во врага под сферой Cyclone — сфера его поглощает, — а Earth бросает камень так, чтобы тот
--       долетел уже после: приказы идут почти одновременно, камень в полёте, пока Cyclone замахивается. Так же
--       сбивается каст или TP врагу под сферой и считается Primal Split ради сбития TP. Cyclone на сферу
--       тратится, только если следом готов камень. Другие варианты: не кидать в сферу ничего; кидать всё равно
--       (как было до 1.12). Cyclone «в другого врага» и Fire Pull в сферу больше не уходят.
--   4п. Версия 1.13:
--       * из меню убраны Astral Pulse («Used abilities») и Void («Retreating brewlings»): в данных игры Void-брюлинга
--         больше нет (если он всё же появится со способностью — она применяется как раньше, без переключателя);
--       * Fire Pull: каждый свой приказ пишется в журнал («[BREW] fire_pull: ...»), а у чужих приказов Fire Pull и
--         приказов с вектором в журнал идут цель и точка — по ручному касту видно, что именно шлёт игра. Формат
--         своего приказа выбирается в меню («Fire: order format», 4 варианта) — в игре он не подтверждён;
--       * «К союзному герою» больше не может выбрать собственного брюлинга (если чит отдаёт их в списке героев);
--       * режим «Smart»: под свою башню рядом → к союзному герою рядом → прочь от остальных врагов;
--       * Fire рвёт Dream Coil союзного Puck («Fire: break Dream Coil»): врага на привязи в досягаемости Fire Pull
--         тянет от центра катушки наружу, если после рывка тот окажется за радиусом обрыва (600). Работает и без
--         клавиши (авто-реакция), пока Fire Pull не выключен;
--       * авто-стойка не трогает стойку ещё секунду после замаха Primal Split (пока герой превращается).
--   4р. Версия 1.14:
--       * метка над Drunken Brawler на панели игры: значок этой способности называется по стойке
--         (brewmaster_drunken_brawler_earth / _storm / _fire ...), поэтому по картинке он не опознавался;
--       * Storm: удар из Wind Walk в комбо («Storm: Wind Walk in combo» → «Strike from invisibility», по умолчанию).
--         Storm применяет Wind Walk по кулдауну, 0.6 с (fade_time) не атакует — подходит, если цель далеко, — затем
--         получает приказ атаки: удар из невидимости идёт с прибавкой урона (140–320 по данным игры). Пока удар не
--         нанесён, Cyclone «в другого врага» Storm не кидает; сбитие каста и диспел остаются (они важнее);
--       * Earth: камень снова летит по кулдауну. «Беречь камень под TP» теперь придерживает его, только когда
--         телепорт некому сбить вместо камня — у Storm не готов Cyclone. Раньше после первого же броска камень
--         оставался «в резерве» до конца боя: у раненого врага почти всегда есть готовый свиток;
--       * Fire Pull: повторный приказ не раньше чем через 0.6 с (Fire успевает дойти до цели).
--       Запуск 1.13 в игре (журнал 2026-12-08): центр Dream Coil находится через OnModifierCreate, приказ Fire Pull
--       в формате 0 уходит, и способность встаёт на кулдаун 8 с.
--   4с. Версия 1.15:
--       * Fire Pull проверяет сам себя. По журналу 1.13–1.14 рывок проходил (цель уезжала ровно на длину рывка),
--         но не в заданную сторону: задано 297° — ушла на 153°, задано 108° — на 140°. Теперь после каждого рывка
--         скрипт сравнивает, куда цель сдвинулась на деле, пишет это в журнал («[BREW] fire_pull result: ...») и,
--         если направление не совпало, сам берёт следующий формат приказа («Fire: pick the order format
--         automatically»); формат, который сработал, остаётся в меню;
--       * Dream Coil рвётся по возможности в сторону союзников: направление рывка — ближайшее к союзному герою
--         (или своей башне), при котором враг всё ещё вылетает за радиус обрыва; без союзников — от центра наружу;
--       * сейв союзника («Fire: save allies»): Fire Pull применяется и на своих. Fire оттаскивает союзного героя от
--         врагов, когда у того мало здоровья и рядом вражеский герой либо он оглушён/в хексе/в корнях под врагом;
--         к союзнику в нескольких шагах Fire подходит сам. Не трогает читающего заклинание или TP, неуязвимого и
--         того, кого держит вражеский Dream Coil (привязь порвалась бы — стан и урон по союзнику);
--       * вкладки Primal Split и Drunken Brawler гаснут по своим главным переключателям («Control brewlings»,
--         «Auto stance»), модуль побега — по своему, как всё меню гаснет по «Enabled».
--   4т. Версия 1.16:
--       * Fire Pull: формат приказа найден в игре (журнал 1.15, 2026-12-08) — приказ вектора несёт и цель, и точку
--         (формат 1): при ручном касте игра шлёт именно так, а после своего рывка в этом формате цель уезжала ровно
--         куда задано (расхождение 0°). Теперь это формат по умолчанию;
--       * сейв союзника: читающего заклинание или TP тоже спасает (рывок каст не сбивает — наблюдение
--         пользователя; выключатель есть); порог здоровья можно выключить (0); новый повод — союзник стоит в
--         области отложенного удара врага (Sun Strike, Torrent, Blood Rite, Nether Blast: радиусы и задержки из
--         данных игры), и рывок выносит его оттуда;
--       * Storm сам подходит на дальность Cyclone (до 400 по умолчанию): и к «другому врагу» рядом с целью комбо,
--         и к тому, кому нужно сбить каст; «другой враг» выбирается ближайший к цели комбо, а не к Storm;
--       * сбитие долгих замахов (Requiem of Souls, Assassinate и другие с замахом от 0.8 с) — камнем или Cyclone,
--         как канальные способности; Cyclone по герою, которого бьём, по умолчанию теперь сбивает и TP, и каналы,
--         и долгие замахи (камень Earth по-прежнему идёт первым);
--       * Dispel Magic не снимает собственный Cyclone: Storm не кидает его, если в область попадает поднятый враг;
--       * модуль побега: направление выбирается так, чтобы путь не упирался в деревья и непроходимые места
--         (Trees.InRadius, GridNav.IsTraversable), по возможности к своей башне; остальные брюлинги прикрывают
--         главного (Earth, без него — Storm, затем Fire: на его месте появляется герой после Primal Split):
--         Storm поднимает преследователя в Cyclone, Fire уносит главного рывком или оттаскивает преследователя.
--   4у. Версия 1.17:
--       * Fire Pull стоит в списке «Используемые способности» вместе с остальными: выключен — Fire сам не тянет
--         нигде (ни цель комбо, ни Dream Coil, ни сейв союзника, ни в побеге), только своей клавишей. Список
--         «Fire: тянуть цель» теперь отвечает только за направление рывка цели комбо («Выкл» — цель комбо не
--         тянуть; сейв и Dream Coil при этом работают). По умолчанию направление — «Умно»: формат приказа
--         проверен в игре (журналы 1.15 и 1.16);
--       * клавиша Fire Pull в «Биндах способностей»: тянет героя, ближайшего к курсору, — врага или союзника.
--   4ф. Версия 1.18 (по журналу матча 2026-12-09: стойка прыгала между ударами, рывок Fire уходил на союзника):
--       * авто-стойка: «я атакую» включается уже по приказу атаки (игрока, Last Hit Helper, комбо), а не по
--         началу замаха, и держится между ударами — не меньше цикла атаки (раньше стойка сбрасывалась через 1 с
--         после замаха, то есть прямо перед следующим ударом). Нажатие Drunken Brawler вручную ставит
--         авто-стойку на паузу;
--       * брюлинги получают приказы в одном тике, а не по одному с общей паузой;
--       * Earth: камень под TP по умолчанию не бережётся; бросок приказывается и чуть издалека (Earth доходит сам);
--       * Fire: рывок сначала идёт в цель комбо, а союзника Fire спасает, когда тянуть цель нельзя (настройка);
--         рывок приказывается издалека — Fire добегает и тянет сразу; «Умно» без башни, союзника и других врагов
--         рядом тянет в сторону ближайшей своей башни (раньше не тянул вовсе);
--       * журнал: у каждого приказа брюлинга — кто, что и по кому; отдельной строкой — почему камень или рывок
--         по цели пока не применяются.
--   4х. Версия 1.19:
--       * метки ВКЛ/ВЫКЛ на слотах инвентаря и на слоте нейтрального предмета в HUD игры: клик убирает предмет из
--         комбо или возвращает (те же переключатели, что списки «Items», «Neutral items» и Blink в «Combo order»);
--       * Storm поднимает Faceless Void в Cyclone, когда тот накрыл Chronosphere союзного героя или нашего
--         брюлинга: без клавиши комбо, с подходом на дальность в обход купола.
--   5. Интерфейс на русском и английском: «Language» = Auto берёт язык интерфейса чита (Localizer.Get),
--      переключается на лету. Пути виджетов (и сохранённые настройки) от языка не зависят: имена остаются
--      английскими, русский текст подставляется через ForceLocalization.
--
-- Все вызовы API сверены с docs/API_INDEX.md (python tools/check_calls.py, tools/luals_check.py).
-- Имена способностей, юнитов и предметов — НЕ из API, а из данных игры в папке чита
-- (assets/data/npc_abilities.json, npc_heroes.json, npc_units.json, items.json; снимок данных от 2026-11-18,
-- загрузчик чита поставил его 2026-12-08 вместо снимка от 2026-03-25 — значения ниже сверены заново).
-- После патча Dota их нужно перепроверить по тем же файлам.
--
-- Допущения, которых нет ни в доке, ни в данных (помечены [допущение] в коде):
--   * каст Drunken Brawler переключает стойку на следующую по кругу;
--   * Primal Split активен, когда у игрока ≥ 2 живых брюлингов (один брюлинг — это компаньон от Aghanim's);
--   * Ability.GetCastRange может вернуть 0 — тогда берётся значение из данных игры;
--   * Fire Pull — способность с векторным наведением; как отдавать такой приказ, дока не описывает.
--     Скрипт шлёт DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION с точкой направления и сразу за ним обычный каст по цели.
--     Ту же пару приказов (30, затем 6) игра шлёт при ручном применении (журнал матча 2026-12-08), но сам приказ
--     скрипта в игре не проверен, поэтому Fire Pull по умолчанию выключен;
--   * «враг применяет способность по герою» определяется косвенно: снаряд способности, летящий в героя; враг в фазе
--     каста, повёрнутый к герою на дальности способности; дебафф от вражеской способности; линейный снаряд по линии
--     героя; в unsafe mode — ещё и точное событие урона (OnEntityHurt);
--   * переагр вражеской башни: башня выбирает цель заново, когда её текущая цель получает приказ атаки по
--     союзному юниту. Это игровая механика, её нет ни в доке API, ни в данных; новую цель башня выбирает сама.
--     В игре не проверено; если два приказа подряд не помогли, скрипт 5 с не повторяет (или выходит из радиуса);
--   * ForceLocalization помечен в доке «не рекомендуется из-за сложности»; вызовы обёрнуты в pcall, чтобы сбой
--     перевода не ломал игровую логику;
--   * новые предметы (4е) применяются по общему правилу «цель в дальности → применить»: из данных игры взяты только
--     тип применения и дальность, а что именно делает предмет, данные не описывают. Нейтральные и новые предметы
--     (Fallen Sky, Skypiercer, Bloodslinger, Starforge и др.) в игре не проверены;
--   * килл-стил считает урон Thunder Clap по уровню из данных игры, умноженный на
--     NPC.GetMagicalArmorDamageMultiplier цели; таланты и усиления урона не учитываются (оценка снизу);
--   * путь иконок способностей "panorama/images/spellicons/<имя>_png.vtex_c" взят из журнала чита (он сам грузит
--     иконки по такому пути); если иконка не загрузилась, вместо неё рисуется подпись;
--   * имена панелей HUD (список способностей "abilities", кнопка "AbilityButton", картинка "AbilityImage") взяты
--     из файлов игры (pak01_dir.vpk: panorama/layout/hud/hud_reborn.vxml_c и dota_hud_ability_panel.vxml_c, снимок
--     2026-12-08) — в доке API их нет. Что GetBounds отдаёт экранные пиксели, а GetImageSrc картинки способности
--     содержит её имя, подтвердил матч 2026-12-08 (журнал: «panel: HUD by image»); сопоставление по порядку и
--     отдельная полоса значков остаются запасными;
--   * клик по метке ловится в OnKeyEvent (KEY_MOUSE1) и игре не отдаётся; если чит не пришлёт событие мыши,
--     срабатывает запасной опрос Input.IsKeyDownOnce. Матч 2026-12-08: событие мыши приходит («toggle … (event)»);
--   * порядок комбо читается через CMenuMultiSelect:List() после перетаскивания (DragAllowed). Дока говорит
--     только «Returns array of itemIds»; что массив идёт в порядке списка, выведено из того, что чит хранит
--     порядок таких списков в gui.json («…_internal_order»). Матч 2026-12-08: List() отдаёт порядок после
--     перетаскивания (строка «[BREW] combo order» в журнале менялась);
--   * Hit & Run: что OnUnitAnimation приходит на замах героя, что поле activity у замаха — ACT_DOTA_ATTACK,
--     ACT_DOTA_ATTACK2 или ACT_DOTA_ATTACK_EVENT, а castpoint — время до удара, в доке не сказано (у полей только
--     названия). Поэтому castpoint принимается, только если он правдоподобен (от половины расчётного до длины цикла
--     атаки), иначе момент удара считается с запасом: NPC.GetAttackAnimPoint (или 0.35 из данных игры), а при
--     замедленной атаке — пропорционально больше (NPC.GetSecondsPerAttack к базовому времени атаки 1.7 из
--     данных игры). Ошибка в сторону позднего шага удар не срывает. Запуск 2026-12-08 (журнал): событие приходит,
--     у обычного удара activity 1503 (ACT_DOTA_ATTACK), у критического — 1505 (ACT_DOTA_ATTACK_EVENT), castpoint —
--     точка атаки с поправкой на скорость (0.35 / playbackRate), цикл — 1.7 / playbackRate;
--   * быстрые стойки: что два приказа Drunken Brawler подряд (в одном тике или в соседних) оба выполнятся, в доке
--     не сказано. Скрипт проверяет результат: если после двойного нажатия стойка сдвинулась только на одну,
--     это пишется в журнал, а после двух таких случаев двойное нажатие отключается до конца матча.
--     Матч 2026-12-08 на 1.11: двойные нажатия проходят в одном тике (строки «auto_stance x2», сбоев нет);
--   * сплит ради TP: время до конца телепорта — меньшее из двух: начало канала (Ability.GetChannelStartTime) плюс
--     3 с из данных игры (2 с при Boots of Travel 2) и время жизни модификатора с «teleporting» в имени. Время
--     на сбитие: каст Primal Split (0.55) + появление брюлингов (split_duration 0.6) + реакция (0.15) + замах
--     способности (камень 0.25 и полёт 800 ед./с, Cyclone 0.4) + запас из меню. Что брюлинги появляются там,
--     где стоял герой, и сразу могут применять способности, — допущение. В игре не проверено;
--   * Linken's Sphere и брюлинги: что сфера поглощает Cyclone в конце замаха, а камень — в момент попадания
--     (а не в момент броска), — игровая механика, её нет ни в доке API, ни в данных игры; на ней построен расчёт
--     «камень долетает после Cyclone». Время замаха берётся из Ability.GetCastPoint, разворот Storm — из
--     NPC.GetTimeToFace, полёт камня — 800 ед./с из данных. В игре не проверено;
--   * Dream Coil: привязь на враге узнаётся по модификатору, у которого способность — puck_dream_coil (имя из
--     данных игры), а кастер — из своей команды. Центр катушки: владелец ауры или кастер этого модификатора, если
--     это не герой; иначе место, записанное в OnModifierCreate у не-героя с модификатором той же способности.
--     Что из этого игра отдаёт на деле, неизвестно: если центр узнать не удалось, Fire не тянет, а в журнал идёт
--     строка «[BREW] coil: ... centre unknown» с тем, что видно у модификатора. Радиус обрыва 600 — из данных;
--   * порядок, в котором герой появляется после Primal Split (на месте Earth, без него — Storm, затем Fire), взят
--     со слов пользователя: в данных игры его нет (у способностей brewmaster_primal_split_*_brewling нет значений);
--   * отложенные удары врага узнаются так же, как центр Dream Coil: модификатор нужной способности появился не у
--     героя (OnModifierCreate) — значит, у точки удара. Приходит ли такое событие для вражеских ударов (Sun Strike
--     врагам не виден), в игре не проверено; в журнале будет строка «[BREW] strike: ...»;
--   * что Fire Pull действует на Earth-брюлинга (у него иммунитет к магии), не проверено: результат рывка пишется
--     в журнал («fire_pull result»);
--   * призванные существа: признака «призванный» в API нет, список семейств — юниты с IsSummoned = 1 в
--     npc_units.json; варианты по уровням узнаются по имени без цифр в конце. У эйдолонов флаг в данных стоит
--     только у lesser — остальные три добавлены как та же семья;
--   * каст издалека (1.18): приказ броска камня и Fire Pull отдаётся, когда цель ещё вне дальности, в расчёте на
--     то, что юнит сам доходит до неё, как при ручном касте. Для пары приказов Fire Pull в игре не проверено:
--     если каста нет 3 с, Fire 2 с бьёт цель и пробует снова, а в журнал идут строки «fire_pull: ... no cast»;
--   * метки на предметах (1.19): имена панелей инвентаря — из файлов игры (см. комментарий у меток). Что адрес
--     картинки слота содержит имя предмета и что NPC.GetItemByIndex считает главные слоты с нуля, в доке нет;
--     что нашлось, пишется в журнал строкой «[BREW] items: ...»;
--   * Chronosphere (1.19): пойманный узнаётся по модификатору способности faceless_void_chronosphere от врага,
--     купол — по такому же модификатору у юнита npc_dota_thinker; что игра отдаёт именно это и что Cyclone
--     действует на Void внутри купола, нет ни в доке, ни в данных игры. В игре не проверено.

---@type UmbrellaScript
local script = {}

--#region Данные игры ---------------------------------------------------------------------------

local ORDER_ID = "brewmaster_script"            -- identifier наших приказов (виден в OnPrepareUnitOrders)
local HERO_NAME = "npc_dota_hero_brewmaster"    -- npc_heroes.json
local BREWLING_PREFIX = "npc_dota_brewmaster_"  -- npc_units.json: ..._earth_1, _storm_1, _fire_1, _void_1

local AB = {                                    -- npc_abilities.json
    clap = "brewmaster_thunder_clap",           -- NO_TARGET, radius 400
    cinder = "brewmaster_cinder_brew",          -- POINT | AOE, cast range 950
    brawler = "brewmaster_drunken_brawler",     -- NO_TARGET | IMMEDIATE, стойки Earth/Storm/Fire
    split = "brewmaster_primal_split",          -- NO_TARGET, duration 16/20/24/24
    boulder = "brewmaster_earth_hurl_boulder",  -- UNIT_TARGET enemy, range 800 (стан)
    dispel = "brewmaster_storm_dispel_magic",   -- POINT | AOE, range 500
    cyclone = "brewmaster_storm_cyclone",       -- UNIT_TARGET enemy, range 600
    wind_walk = "brewmaster_storm_wind_walk",   -- NO_TARGET | IMMEDIATE
    pulse = "brewmaster_void_astral_pulse",     -- NO_TARGET, radius 500
    pull = "brewmaster_fire_pull",              -- UNIT_TARGET | VECTOR_TARGETING, team BOTH, range 150, pull 400/500/600/700
}

-- Запасные значения дальности из данных игры, если Ability.GetCastRange вернёт 0 [допущение]
local RANGE = { cinder = 950, boulder = 800, cyclone = 600, dispel = 500, pulse = 500, blink = 1200, pull = 150 }
local DISPEL_RADIUS = 600                       -- brewmaster_storm_dispel_magic.radius
-- Версия 1.11, расчёт «успеют ли брюлинги сбить TP»: до Primal Split самих брюлингов и их способностей нет, поэтому
-- времена берутся из данных игры: split_duration у brewmaster_primal_split, AbilityCastPoint у Hurl Boulder и
-- Cyclone, AbilityChannelTime у item_tpscroll и tp_channel_time у item_travel_boots_2. react — период авто-реакций.
local SPLIT = { delay = 0.6, boulder_point = 0.25, cyclone_point = 0.4, tp_channel = 3.0, tp_channel_bot2 = 2.0,
    bot2 = "item_travel_boots_2", react = 0.15,
    ww_fade = 0.6 }     -- brewmaster_storm_wind_walk.fade_time: через столько после каста наступает невидимость
local BOULDER_SPEED = 800                       -- brewmaster_earth_hurl_boulder.speed (скорость полёта камня)
local PULL_DISTANCE = { 400, 500, 600, 700 }    -- brewmaster_fire_pull.pull_distance по уровням
local SPLIT_DURATION = { 16, 20, 24, 24 }       -- brewmaster_primal_split.duration по уровням

local BLINKS = { "item_arcane_blink", "item_overwhelming_blink", "item_swift_blink", "item_blink" }
local TP_ITEM = "item_tpscroll"                 -- items.json: CHANNELLED, AbilityChannelTime 3

---@class BrewItem
---@field label string                       имя в меню (название предмета, не переводится)
---@field names string[]                     внутренние имена (items.json), первое найденное используется
---@field kind "target"|"point"|"notarget"|"self"  AbilityBehavior из items.json; "self" — UNIT_TARGET по союзнику, кидаем на себя
---@field range number                       запасная дальность / дистанция срабатывания для notarget и self
---@field phase 1|2                          1 — до Cinder Brew/Thunder Clap, 2 — после
---@field default boolean                    включён ли по умолчанию
---@field disable? boolean                   не тратить, если цель уже оглушена/в хексе
---@field charges? boolean                   нужны заряды (ItemRequiresCharges)
---@field min_range? number                  не применять ближе этой дистанции
---@field after_spells? boolean              только когда Cinder Brew и Thunder Clap уже недоступны
---@field neutral? boolean                   нейтральный предмет (отдельный список в меню)
---@field hp_below? string                   имя слайдера в ui: применять, только если HP героя ниже порога, %
---@field hp_above? string                   имя слайдера в ui: применять, только если HP героя выше порога, %
---@field needs_spells? boolean              только пока есть на что тратить ману (Cinder Brew / Thunder Clap)
---@field stun_opt? boolean                  по оглушённой цели — только если отмечен в «Use on disabled target»
---@field no_root? boolean                   предмет-перемещение: не работает в корнях (ROOT_DISABLES)
---@field channel? number                    канальный предмет: столько секунд герой занят (AbilityChannelTime)
---@field interrupts? boolean                сбивает канальный каст цели (стан или хекс по данным предмета)

---@type BrewItem[]
local ITEMS = {
    -- фаза 1: защита, дизейблы, усиление урона
    { label = "Black King Bar", names = { "item_black_king_bar" }, kind = "notarget", range = 700, phase = 1, default = false },
    { label = "Blade Mail", names = { "item_blade_mail" }, kind = "notarget", range = 700, phase = 1, default = false },
    { label = "Abyssal Blade", names = { "item_abyssal_blade" }, kind = "target", range = 175, phase = 1, default = true, disable = true, interrupts = true },   -- stun_duration
    { label = "Scythe of Vyse", names = { "item_sheepstick" }, kind = "target", range = 800, phase = 1, default = true, disable = true, interrupts = true },   -- sheep_duration
    { label = "Rod of Atos", names = { "item_rod_of_atos" }, kind = "target", range = 1100, phase = 1, default = true, disable = true },
    { label = "Gleipnir", names = { "item_gungir" }, kind = "point", range = 1100, phase = 1, default = true, disable = true },
    { label = "Orchid", names = { "item_orchid" }, kind = "target", range = 900, phase = 1, default = true, stun_opt = true },
    { label = "Bloodthorn", names = { "item_bloodthorn" }, kind = "target", range = 900, phase = 1, default = true, stun_opt = true },
    { label = "Nullifier", names = { "item_nullifier" }, kind = "target", range = 900, phase = 1, default = true },
    { label = "Heaven's Halberd", names = { "item_heavens_halberd" }, kind = "target", range = 500, phase = 1, default = true },
    { label = "Harpoon", names = { "item_harpoon" }, kind = "target", range = 700, phase = 1, default = true, min_range = 250 },
    { label = "Veil of Discord", names = { "item_veil_of_discord" }, kind = "notarget", range = 800, phase = 1, default = true },   -- debuff_radius 900
    -- фаза 2: после своих заклинаний
    { label = "Shiva's Guard", names = { "item_shivas_guard" }, kind = "notarget", range = 700, phase = 2, default = true },       -- blast_radius 840
    { label = "Dagon", names = { "item_dagon_5", "item_dagon_4", "item_dagon_3", "item_dagon_2", "item_dagon" }, kind = "target", range = 640, phase = 2, default = true },
    { label = "Spirit Vessel", names = { "item_spirit_vessel" }, kind = "target", range = 750, phase = 2, default = true, charges = true },
    { label = "Urn of Shadows", names = { "item_urn_of_shadows" }, kind = "target", range = 750, phase = 2, default = true, charges = true },
    { label = "Disperser", names = { "item_disperser" }, kind = "target", range = 600, phase = 2, default = true },
    { label = "Diffusal Blade", names = { "item_diffusal_blade" }, kind = "target", range = 600, phase = 2, default = true },
    { label = "Mask of Madness", names = { "item_mask_of_madness" }, kind = "notarget", range = 300, phase = 2, default = false, after_spells = true },

    -- Версия 1.4: предметы из списков встроенного скрипта (gui.json чита: Items Usage). Тип и дальность — из
    -- items.json (снимок 2026-11-18), включённость по умолчанию — как во встроенном, кроме канальных (выключены:
    -- двухсекундный канал посреди комбо ближнего боя — спорное решение, включается вручную).
    { label = "Satanic", names = { "item_satanic" }, kind = "notarget", range = 700, phase = 1, default = true, hp_below = "cond_satanic" },
    { label = "Bloodstone", names = { "item_bloodstone" }, kind = "notarget", range = 900, phase = 1, default = true, hp_below = "cond_bloodstone" },
    { label = "Soul Ring", names = { "item_soul_ring" }, kind = "notarget", range = 1500, phase = 1, default = true, hp_above = "cond_soul_ring", needs_spells = true },
    { label = "Mjollnir (static on self)", names = { "item_mjollnir" }, kind = "self", range = 600, phase = 1, default = true },       -- team FRIENDLY, range 800
    { label = "Phase Boots", names = { "item_phase_boots" }, kind = "notarget", range = 1500, phase = 1, default = true, min_range = 250 },
    { label = "Fallen Sky", names = { "item_fallen_sky" }, kind = "point", range = 1200, phase = 1, default = true, disable = true, no_root = true, min_range = 300 },
    { label = "Ethereal Blade", names = { "item_ethereal_blade" }, kind = "target", range = 800, phase = 1, default = false },         -- цель становится неуязвимой к атакам
    { label = "Skypiercer", names = { "item_skypiercer" }, kind = "target", range = 500, phase = 1, default = true },
    { label = "Manta Style", names = { "item_manta" }, kind = "notarget", range = 350, phase = 2, default = true },
    { label = "Blood Grenade", names = { "item_blood_grenade" }, kind = "point", range = 900, phase = 2, default = true },
    { label = "Bloodslinger", names = { "item_bloodslinger" }, kind = "point", range = 1200, phase = 2, default = true },
    { label = "Meteor Hammer", names = { "item_meteor_hammer" }, kind = "point", range = 600, phase = 2, default = false, channel = 2 },
    { label = "Starforge", names = { "item_starforge" }, kind = "point", range = 600, phase = 2, default = false, channel = 2 },

    -- Нейтральные предметы (список встроенного: Neutral Items). Что делает каждый, данные игры не описывают —
    -- известны только тип применения и дальность, поэтому правило общее: цель рядом → применить.
    { label = "Brick", names = { "item_brick" }, kind = "target", range = 600, phase = 1, default = true, neutral = true },
    { label = "Crippling Crossbow", names = { "item_crippling_crossbow" }, kind = "target", range = 700, phase = 1, default = true, neutral = true },
    { label = "Ash Legion Shield", names = { "item_ash_legion_shield" }, kind = "notarget", range = 700, phase = 1, default = true, neutral = true },   -- block_radius 800
    { label = "Minotaur Horn", names = { "item_minotaur_horn" }, kind = "notarget", range = 600, phase = 1, default = true, neutral = true },
    { label = "Jidi Pollen Bag", names = { "item_jidi_pollen_bag" }, kind = "notarget", range = 800, phase = 1, default = true, neutral = true },       -- debuff_radius 900
    { label = "Kobold Cup", names = { "item_kobold_cup" }, kind = "notarget", range = 900, phase = 1, default = true, neutral = true },                 -- buff_radius 1000
    { label = "Polliwog Charm (on self)", names = { "item_polliwog_charm" }, kind = "self", range = 900, phase = 1, default = true, neutral = true },   -- team FRIENDLY
    { label = "Heavy Blade", names = { "item_heavy_blade" }, kind = "point", range = 700, phase = 2, default = true, neutral = true },                  -- radius 300, team BOTH
    { label = "Demonicon", names = { "item_demonicon" }, kind = "notarget", range = 900, phase = 2, default = true, neutral = true },
    { label = "Riftshadow Prism", names = { "item_riftshadow_prism" }, kind = "notarget", range = 900, phase = 2, default = true, neutral = true },
    { label = "Idol of Screeauk", names = { "item_idol_of_screeauk" }, kind = "notarget", range = 600, phase = 2, default = false, neutral = true },
}

-- Командные предметы (встроенный: Support Settings → «Use if Teammates»). Радиусы — items.json: heal_radius /
-- barrier_radius / aura_radius / radius = 1200. default — сколько союзных героев (считая себя) должно быть в радиусе;
-- 0 — не использовать. heal — лечащий предмет: нужен ещё и раненый союзник.
---@type {label: string, name: string, radius: number, default: integer, heal?: boolean}[]
local TEAM_ITEMS = {
    { label = "Mekansm", name = "item_mekansm", radius = 1200, default = 3, heal = true },
    { label = "Guardian Greaves", name = "item_guardian_greaves", radius = 1200, default = 3, heal = true },
    { label = "Pipe of Insight", name = "item_pipe", radius = 1200, default = 3 },
    { label = "Crimson Guard", name = "item_crimson_guard", radius = 1200, default = 3 },
    { label = "Boots of Bearing", name = "item_boots_of_bearing", radius = 1200, default = 3 },
    { label = "Drum of Endurance", name = "item_ancient_janggo", radius = 1200, default = 0 },
}

-- brewmaster_thunder_clap.damage по уровням (npc_abilities.json), тип урона — магический. Для килл-стила.
local CLAP_DAMAGE = { 80, 160, 240, 320 }

-- Источники пробивания уклонения у атакующего (для выбора стойки в дуэли) и шанс каждого в процентах.
--   group "pierce"    — пассивный шанс пробить уклонение: items.json, значение bonus_chance (MKB 80, Javelin 25;
--                       в снимке от 2026-11-18 у item_javelin стоит IsObsolete = 1, запись оставлена на случай,
--                       если предмет всё же встретится);
--   group "lightning" — атака с цепной молнией проходит сквозь уклонение: items.json, chain_chance 25
--                       (про Mjollnir — со слов пользователя; у Maelstrom в данных та же механика и то же число).
-- Внутри группы берётся наибольший шанс, группы складываются как независимые события.
---@type {label: string, name: string, chance: number, group: "pierce"|"lightning"}[]
local PIERCE_ITEMS = {
    { label = "Monkey King Bar (80%)", name = "item_monkey_king_bar", chance = 80, group = "pierce" },
    { label = "Javelin (25%)", name = "item_javelin", chance = 25, group = "pierce" },
    { label = "Mjollnir (25%)", name = "item_mjollnir", chance = 25, group = "lightning" },
    { label = "Maelstrom (25%)", name = "item_maelstrom", chance = 25, group = "lightning" },
}
-- Bloodthorn — отдельное правило стоек, а не источник из списка выше: пока на герое висит дебафф от
-- item_bloodthorn, атаки по нему попадают всегда (со слов пользователя), поэтому стойка — всегда Earth,
-- даже если герой не отвечает на атаки.
local BLOODTHORN_ITEM = "item_bloodthorn"

local MS = Enum.ModifierState
local STANCE = Enum.DrunkenBrawlerState
local DMG = Enum.DamageTypes
local ENEMY = Enum.TeamType.TEAM_ENEMY
local FRIEND = Enum.TeamType.TEAM_FRIEND
-- Клавиша по умолчанию для Bind. В доке второй аргумент помечен необязательным, но чит без него падает при
-- загрузке скрипта (проверено в игре 2026-12-08: «stack index 3, expected number, received no value»).
local NO_KEY = Enum.ButtonCode.KEY_NONE

--#endregion

--#region Локализация ---------------------------------------------------------------------------

---Текущий язык интерфейса скрипта.
---@type "en"|"ru"
local lang = "en"

-- Строки оверлея
local TEXT = {
    en = { earth = "Earth", storm = "Storm", fire = "Fire", split = "Primal Split: %.1f",
        set_key = "Brewmaster: set Combo key in menu", target = "target", escape = "ESCAPE MODE",
        on = "ON", off = "OFF", click = "click to toggle",
        src_own = "Script: %s, %.1f s ago", src_signed = "Another script '%s': %s, %.1f s ago",
        src_manual = "Not the script (by hand or the cheat): %s, %.1f s ago",
        move = "move", attack = "attack", cast = "ability", stop = "stop", order = "order",
        combo_order = "Combo order: ", stance_on = "Auto stance: ON", stance_off = "Auto stance: OFF" },
    ru = { earth = "Земля", storm = "Буря", fire = "Огонь", split = "Primal Split: %.1f",
        set_key = "Brewmaster: назначьте клавишу комбо в меню", target = "цель", escape = "РЕЖИМ ПОБЕГА",
        on = "ВКЛ", off = "ВЫКЛ", click = "клик — переключить",
        src_own = "Скрипт: %s, %.1f с назад", src_signed = "Другой скрипт «%s»: %s, %.1f с назад",
        src_manual = "Не скрипт (вручную или чит): %s, %.1f с назад",
        move = "движение", attack = "атака", cast = "способность", stop = "стоп", order = "приказ",
        combo_order = "Порядок комбо: ", stance_on = "Авто-стойка: ВКЛ", stance_off = "Авто-стойка: ВЫКЛ" },
}

-- Варианты выпадающих списков (значение виджета — индекс с 0, от языка не зависит)
local OPTS = {
    stance = { en = { "Don't change", "Earth", "Storm", "Fire" }, ru = { "Не менять", "Земля", "Буря", "Огонь" } },
    target = { en = { "Nearest to cursor", "Nearest to hero" }, ru = { "Ближайший к курсору", "Ближайший к герою" } },
    cyclone = { en = { "Off", "Another enemy", "Main target" }, ru = { "Выкл", "Другой враг", "Основная цель" } },
    pull = { en = { "Off", "To allied tower", "To allied hero", "Away from other enemies", "To cursor", "Smart" },
        ru = { "Выкл", "Под свою башню", "К союзному герою", "Прочь от остальных врагов", "К курсору", "Умно" } },
    pull_format = { en = { "Vector, then cast", "Vector with the target, then cast", "Cast, then vector", "Cast with the vector point" },
        ru = { "Вектор, затем каст", "Вектор с целью, затем каст", "Каст, затем вектор", "Каст с точкой вектора" } },
    duel = { en = { "As 'I attack'", "As 'I am attacked'", "By enemy items" },
        ru = { "Как «я атакую»", "Как «меня атакуют»", "По предметам врага" } },
    linkens = { en = { "Cast anyway", "Don't cast into it", "Break it first" },
        ru = { "Кидать всё равно", "Не кидать в него", "Сначала сбить" } },
    focus = { en = { "Combo target", "Weakest enemy" }, ru = { "Цель комбо", "Самый слабый враг" } },
    tower = { en = { "Off", "Shift aggro to Earth / creeps", "Shift aggro, else leave range", "Leave range" },
        ru = { "Выкл", "Переагр на Earth / крипов", "Переагр, иначе выйти из радиуса", "Выйти из радиуса" } },
    dispel_ally = { en = { "Off", "Silence, root, disarm", "Any dispellable debuff" },
        ru = { "Выкл", "Безмолвие, корни, обезоруживание", "Любой снимаемый дебафф" } },
    panel = { en = { "Off", "Above abilities (HUD)", "Separate strip" }, ru = { "Выкл", "Над способностями (HUD)", "Отдельная полоса" } },
    cyclone_focus = { en = { "Never", "Only to cancel TP", "TP, channels and long casts" },
        ru = { "Никогда", "Только сбить TP", "TP, каналы и долгие замахи" } },
    tp_split = { en = { "Off", "Combo target, key held", "Any enemy hero, key held", "Any enemy hero, without key" },
        ru = { "Выкл", "Цель комбо, клавиша зажата", "Любой вражеский герой, клавиша зажата", "Любой вражеский герой, без клавиши" } },
    sp_linkens = { en = { "Cast anyway", "Don't cast into it", "Cyclone breaks it, the boulder follows" },
        ru = { "Кидать всё равно", "Не кидать в него", "Cyclone сбивает, следом камень" } },
    wind_walk = { en = { "Off", "To reach a far target", "Strike from invisibility" },
        ru = { "Выкл", "Догнать далёкую цель", "Удар из невидимости" } },
    hr_style = { en = { "To enemy", "To cursor" }, ru = { "К врагу", "К курсору" } },
    hr_cant = { en = { "Follow the target", "Move to cursor", "Stand still" }, ru = { "Идти за целью", "Идти к курсору", "Стоять" } },
    pull_first = { en = { "Combo target", "Ally save" }, ru = { "Цель комбо", "Спасение союзника" } },
}

---@class LocEntry
---@field widget any                              виджет или группа (у всех есть ForceLocalization)
---@field en string
---@field ru string
---@field tip_en? string
---@field tip_ru? string
---@field items? {en: string[], ru: string[]}     варианты комбобокса на обоих языках
---@field tips? {en: table<string, string>, ru: table<string, string>}  подсказки элементов списка с картинками

---@type LocEntry[]
local loc = {}

---Регистрирует виджет для перевода и возвращает его же.
---@generic T
---@param widget T
---@param en string
---@param ru string
---@param tip_en? string
---@param tip_ru? string
---@param items? {en: string[], ru: string[]}
---@param tips? {en: table<string, string>, ru: table<string, string>}
---@return T
local function L(widget, en, ru, tip_en, tip_ru, items, tips)
    loc[#loc + 1] = { widget = widget, en = en, ru = ru, tip_en = tip_en, tip_ru = tip_ru, items = items, tips = tips }
    return widget
end

local labels_forced = false   -- ForceLocalization уже вызывался (значит, при возврате к английскому текст надо вернуть)

---Применяет текущий язык ко всем зарегистрированным виджетам.
---@param update_items boolean  обновить и варианты комбобоксов (нужно только при смене языка на лету)
local function apply_language(update_items)
    local ru = lang == "ru"
    for _, e in ipairs(loc) do
        local w = e.widget
        -- pcall: ForceLocalization в доке помечен как «сложный»; сбой перевода не должен ронять скрипт
        if ru or labels_forced then
            pcall(w.ForceLocalization, w, ru and e.ru or e.en)
        end
        if e.tip_en then
            pcall(w.ToolTip, w, ru and (e.tip_ru or e.tip_en) or e.tip_en)
        end
        if e.tips then
            pcall(w.UpdateToolTips, w, e.tips[lang])     -- у запасного MultiCombo такого метода нет — pcall это переживёт
        end
        if update_items and e.items then
            local ok, current = pcall(w.Get, w)
            if ok then
                pcall(w.Update, w, e.items[lang], current)   -- значение — индекс, сохраняем его
                pcall(w.Set, w, current)
            end
        end
    end
    if ru then labels_forced = true end
end

--#endregion

--#region Меню ----------------------------------------------------------------------------------

-- Menu.Create(first, section, second, third, group): CMenuGroup — документированная 5-аргументная форма.
-- Имена виджетов всегда английские: это их путь и ключ сохранённых настроек.
--
-- Версия 1.5: меню по образцу встроенного скрипта героя — вкладка героя с тремя внутренними вкладками, группы,
-- иконки способностей и предметов, списки с картинками (CMenuMultiSelect), второстепенные настройки под
-- шестерёнками (CMenuGearAttachment). Названия третьих вкладок перевести нельзя (у CThirdTab нет
-- ForceLocalization), поэтому взяты строки, которые чит переводит сам по своему словарю (Main Settings), и
-- названия способностей. Всё оформление — в pcall: ошибка в иконке не должна срывать загрузку скрипта.

-- Пути картинок — по образцу примеров доки: panorama/images/spellicons/<способность>_png.vtex_c,
-- panorama/images/items/<предмет без item_>_png.vtex_c, panorama/images/heroes/icons/<герой>_png.vtex_c.
---@param ability_name string
---@return string
local function spell_icon(ability_name)
    return "panorama/images/spellicons/" .. ability_name .. "_png.vtex_c"
end

---@param item_name string
---@return string
local function item_icon(item_name)
    return "panorama/images/items/" .. item_name:gsub("^item_", "") .. "_png.vtex_c"
end

-- Глифы FontAwesome. В доке API есть только шестерёнка ("" — значение по умолчанию у Gear); остальные коды —
-- стандартные глифы FontAwesome, взяты не из доки. Если глиф окажется не тем, меняется одна строка здесь.
local FA = {
    gear = "\u{f013}", bars = "\u{f0c9}", check = "\u{f00c}", keyboard = "\u{f11c}", crosshairs = "\u{f05b}",
    shield = "\u{f132}", eye = "\u{f06e}", users = "\u{f0c0}", bolt = "\u{f0e7}", exit = "\u{f08b}",
    clock = "\u{f017}", language = "\u{f1ab}", list = "\u{f03a}", wrench = "\u{f0ad}",
}

---Ставит виджету или вкладке картинку (путь panorama/...) либо глиф FontAwesome. Возвращает тот же объект.
---@generic T
---@param widget T
---@param image string
---@return T
local function icon(widget, image)
    ---@type any
    local target = widget          -- Image и Icon есть у всех виджетов и вкладок, но общего класса у них нет
    local method = image:sub(1, 9) == "panorama/" and "Image" or "Icon"
    -- Смещение в доке необязательное ({0, 0}); обязательно ли оно на деле, неизвестно (GOTCHAS §13), поэтому
    -- сначала пробуем с явным смещением, затем без него.
    if not pcall(function() target[method](target, image, Vec2(0.0, 0.0)) end) then
        pcall(function() target[method](target, image) end)
    end
    return widget
end

---Список с картинками (CMenuMultiSelect), идентификатор элемента — его подпись.
---Формат элементов в доке противоречив (GOTCHAS §1): в сигнатуре поля названы, в примере — позиционный массив
---{ id, путь, включён }. Берём форму из примера; если чит её не примет, откатываемся на текстовый MultiCombo —
---у обоих виджетов одинаковые :Get(id) и :SetCallback.
---@param parent CMenuGroup|CMenuGearAttachment
---@param name string
---@param entries {[1]: string, [2]: string, [3]: boolean}[]
---@return CMenuMultiSelect|CMenuMultiComboBox
local function icon_list(parent, name, entries)
    local ok, widget = pcall(function() return parent:MultiSelect(name, entries, true) end)
    if ok and widget then
        local tips = {}
        for _, entry in ipairs(entries) do tips[entry[1]] = entry[1] end
        pcall(function() widget:UpdateToolTips(tips) end)       -- при наведении — название элемента
        return widget
    end
    local labels, enabled = {}, {}
    for i, entry in ipairs(entries) do
        labels[i] = entry[1]
        if entry[3] then enabled[#enabled + 1] = entry[1] end
    end
    return parent:MultiCombo(name, labels, enabled)
end

-- Шестерёнки и строки-заголовки: в таблицу ui они не попадают, а гасить при выключенном скрипте их тоже нужно.
-- scopes (версия 1.15): шестерёнка или строка -> вкладка, по главному переключателю которой она гаснет;
-- current — вкладка, чьи виджеты сейчас создаются.
---@type any
local menu_parts = { scopes = {} }

---Шестерёнка с настройками у виджета. Значок и мелкий шрифт передаём явно (GOTCHAS §13).
---Если чит шестерёнку не создал (или нет самого виджета-строки), возвращается группа: настройки лягут прямо в неё,
---меню станет длиннее, но скрипт загрузится — ошибка на верхнем уровне отменила бы его целиком.
---@param widget CMenuSwitch|CMenuLabel|CMenuComboBox|CMenuBind|CMenuSliderInt|nil
---@param name string
---@param ru string
---@param glyph? string
---@param group? CMenuGroup  куда класть настройки, если шестерёнки не будет (по умолчанию — родитель виджета)
---@return CMenuGearAttachment|CMenuGroup
local function gear(widget, name, ru, glyph, group)
    if widget then
        local owner = widget
        local ok, attachment = pcall(function() return owner:Gear(name, glyph or FA.gear, true) end)
        if ok and attachment then
            menu_parts[#menu_parts + 1] = attachment
            if menu_parts.current then menu_parts.scopes[attachment] = menu_parts.current end
            return L(attachment, name, ru)
        end
        return group or owner:Parent()
    end
    return assert(group, "Brewmaster: no group for the settings of '" .. name .. "'")
end

---Строка-заголовок с картинкой (CMenuLabel), к которой крепится шестерёнка со списком настроек.
---Картинку передаём сразу в конструктор: обязателен ли у Label второй аргумент, в игре не проверено.
---@param group CMenuGroup
---@param name string
---@param ru string
---@param image string
---@return CMenuLabel?
local function row(group, name, ru, image)
    local ok, label = pcall(function() return group:Label(name, image) end)
    if ok and label then
        menu_parts[#menu_parts + 1] = label
        if menu_parts.current then menu_parts.scopes[label] = menu_parts.current end
        return L(label, name, ru)
    end
    return nil
end

local g_hero = Menu.Create("General", "Main", "Brewmaster", "Main Settings", "Hero Settings")
local tab_main = g_hero:Parent()                      -- CThirdTab
local second_tab = tab_main:Parent()                  -- CSecondTab
local tab_split = second_tab:Create("Primal Split")
local tab_stance = second_tab:Create("Drunken Brawler")
icon(second_tab, "panorama/images/heroes/icons/npc_dota_hero_brewmaster_png.vtex_c")   -- путь по образцу из cmenugroup.md
icon(tab_main, FA.gear)
icon(tab_split, spell_icon(AB.split))
icon(tab_stance, spell_icon(AB.brawler))

-- Группы лежат в одной таблице, а не в десяти локальных переменных: у главной функции Lua предел в 200 локальных.
local G = {}
-- вкладка «Main Settings»
G.auto = tab_main:Create("Auto Usage", Enum.GroupSide.Left)
G.items = tab_main:Create("Items Settings", Enum.GroupSide.Right)
G.overlay = tab_main:Create("Drawing", Enum.GroupSide.Right)
-- вкладка «Primal Split»
G.split = tab_split:Create("Primals Abilities", Enum.GroupSide.Left)
G.micro = tab_split:Create("Micro", Enum.GroupSide.Left)
G.keys = tab_split:Create("Abilities Binds", Enum.GroupSide.Right)
G.escape = tab_split:Create("Escape Module", Enum.GroupSide.Right)
-- вкладка «Drunken Brawler»
G.stance = tab_stance:Create("Auto Drunken Brawler", Enum.GroupSide.Left)
G.react = tab_stance:Create("Enemy Ability", Enum.GroupSide.Right)
G.duel = tab_stance:Create("Duel", Enum.GroupSide.Right)

L(g_hero, "Hero Settings", "Настройки героя")
L(G.auto, "Auto Usage", "Авто-использование")
L(G.items, "Items Settings", "Настройки предметов")
L(G.overlay, "Drawing", "Отображение")
L(G.split, "Primals Abilities", "Способности брюлингов")
L(G.micro, "Micro", "Микроконтроль")
L(G.keys, "Abilities Binds", "Бинды способностей")
L(G.escape, "Escape Module", "Модуль побега")
L(G.stance, "Auto Drunken Brawler", "Авто Drunken Brawler")
L(G.react, "Enemy Ability", "Способность врага")
L(G.duel, "Duel", "Дуэль")

local STANCE_BY_OPTION = {
    [1] = STANCE.DRUNKEN_BRAWLER_STATE_EARTH,
    [2] = STANCE.DRUNKEN_BRAWLER_STATE_STORM,
    [3] = STANCE.DRUNKEN_BRAWLER_STATE_FIRE,
}

local ui = {}

-- ===== вкладка «Main Settings», группа «Hero Settings» =====
ui.enabled = icon(L(g_hero:Switch("Enabled", true), "Enabled", "Включено"), FA.check)
local gear_general = gear(ui.enabled, "Script settings", "Настройки скрипта")
-- Язык создаётся раньше остальных: списки сразу строятся на нужном языке.
ui.lang = icon(L(gear_general:Combo("Language", { "Auto", "English", "Русский" }, 0), "Language", "Язык",
    "Auto follows the cheat interface language.", "Auto — язык интерфейса чита."), FA.language)

---Язык по настройке; Auto — язык интерфейса чита, затем язык игры.
---@return "en"|"ru"
local function resolve_language()
    local choice = ui.lang:Get()
    if choice == 1 then return "en" end
    if choice == 2 then return "ru" end
    -- "Enabled" есть в словаре чита (localizer/ru.json); Localizer.Get возвращает перевод на текущем языке чита.
    -- Кириллица в UTF-8 начинается с байтов 0xD0/0xD1.
    local probe = Localizer.Get("Enabled")
    if probe and probe:find("[\208\209]") then return "ru" end
    local game_language = Steam.GetGameLanguage()
    if game_language and game_language:lower():find("rus", 1, true) then return "ru" end
    return "en"
end

lang = resolve_language()

---Комбобокс с вариантами на текущем языке.
---@param group CMenuGroup|CMenuGearAttachment
---@param name string
---@param items {en: string[], ru: string[]}
---@param default integer
---@param ru string
---@param tip_en? string
---@param tip_ru? string
---@return CMenuComboBox
local function combo(group, name, items, default, ru, tip_en, tip_ru)
    return L(group:Combo(name, items[lang], default), name, ru, tip_en, tip_ru, items)
end

ui.order_delay = icon(L(gear_general:Slider("Order delay, ms", 50, 500, 120, "%d"), "Order delay, ms", "Пауза между приказами, мс",
    "Minimum pause between the script's orders.",
    "Минимальная пауза между приказами скрипта."), FA.clock)
ui.debug = icon(L(gear_general:Switch("Log orders", true), "Log orders", "Писать приказы в журнал",
    "Writes a line to the cheat console for every order of the script: which module gave it. Needed to find out why the hero acts by itself.",
    "Пишет в консоль чита строку на каждый приказ скрипта: какой модуль его отдал. Нужно, чтобы выяснить, почему герой действует сам."), FA.list)

ui.key = icon(L(g_hero:Bind("Combo key", NO_KEY), "Combo key", "Клавиша комбо",
    "While held, the combo runs on the chosen target. The target is locked until the key is released.",
    "Пока клавиша зажата — выполняется комбо по выбранной цели. Цель фиксируется до отпускания клавиши."), FA.keyboard)
-- Версия 1.9: порядок комбо. Шаги можно перетаскивать (DragAllowed): чем выше шаг, тем раньше он применяется;
-- галочка — участвует ли шаг в комбо. Порядок читается через List(). Встроенные скрипты чита хранят порядок таких
-- списков в gui.json отдельным ключом «…_internal_order» (например, Abilities у Shadow Shaman).
-- Идентификаторы шагов английские — это ключи сохранённых настроек; русские названия — в names и tips.
local STEPS = {
    order = { "Blink", "Disables and buffs", "Cinder Brew", "Thunder Clap", "Other items", "Primal Split" },   -- по умолчанию
    ---@type table<string, boolean>
    known = {},
    names = {
        en = { ["Blink"] = "Blink", ["Disables and buffs"] = "disables and buffs", ["Cinder Brew"] = "Cinder Brew",
            ["Thunder Clap"] = "Thunder Clap", ["Other items"] = "other items", ["Primal Split"] = "Primal Split" },
        ru = { ["Blink"] = "Blink", ["Disables and buffs"] = "дизейблы и баффы", ["Cinder Brew"] = "Cinder Brew",
            ["Thunder Clap"] = "Thunder Clap", ["Other items"] = "остальные предметы", ["Primal Split"] = "Primal Split" },
    },
    tips = {
        en = { ["Blink"] = "Blink to the target", ["Disables and buffs"] = "Items: protection, disables, damage amplification (BKB, Abyssal Blade, Scythe of Vyse, Orchid, Veil of Discord and others)",
            ["Cinder Brew"] = "Cinder Brew", ["Thunder Clap"] = "Thunder Clap",
            ["Other items"] = "The rest of the items (Shiva's Guard, Dagon, Urn of Shadows, Diffusal Blade, Manta Style and others)",
            ["Primal Split"] = "Primal Split - its conditions are under the gear below" },
        ru = { ["Blink"] = "Blink к цели", ["Disables and buffs"] = "Предметы: защита, дизейблы, усиление урона (BKB, Abyssal Blade, Scythe of Vyse, Orchid, Veil of Discord и другие)",
            ["Cinder Brew"] = "Cinder Brew", ["Thunder Clap"] = "Thunder Clap",
            ["Other items"] = "Остальные предметы (Shiva's Guard, Dagon, Urn of Shadows, Diffusal Blade, Manta Style и другие)",
            ["Primal Split"] = "Primal Split — условия под шестерёнкой ниже" },
    },
}
for _, id in ipairs(STEPS.order) do STEPS.known[id] = true end
ui.combo_order = L(icon_list(g_hero, "Combo order", {
    { "Blink", item_icon("item_blink"), true },
    { "Disables and buffs", item_icon("item_abyssal_blade"), true },
    { "Cinder Brew", spell_icon(AB.cinder), true },
    { "Thunder Clap", spell_icon(AB.clap), true },
    { "Other items", item_icon("item_dagon"), true },
    { "Primal Split", spell_icon(AB.split), false },
}), "Combo order", "Порядок комбо",
    "Steps of the combo. Drag to reorder: the higher a step, the earlier it is used; unchecked steps are skipped. Each moment the first step that has something to do is performed, attacking comes last. The ability switches are also shown above the abilities on the game HUD.",
    "Шаги комбо. Перетаскивайте, чтобы поменять порядок: чем выше шаг, тем раньше он применяется; шаг без галочки пропускается. В каждый момент выполняется первый шаг, которому есть что делать, атака — последней. Переключатели способностей видны и над способностями на панели игры.",
    nil, STEPS.tips)
do
    ---@type any
    local order_list = ui.combo_order          -- у запасного MultiCombo перетаскивания нет: порядок останется по умолчанию
    pcall(function() order_list:DragAllowed(true) end)

    local split_row = row(g_hero, "Primal Split in combo", "Primal Split в комбо", spell_icon(AB.split))
    local gear_split = gear(split_row, "Primal Split conditions", "Условия Primal Split", FA.gear, g_hero)
    ui.split_wait = L(gear_split:Switch("Split: wait for abilities above it", true), "Split: wait for abilities above it", "Сплит: ждать способности выше по списку",
        "Primal Split is not cast while Cinder Brew or Thunder Clap placed above it in the combo order is still ready to be used.",
        "Primal Split не нажимается, пока готовы к применению Cinder Brew или Thunder Clap, стоящие выше него в порядке комбо.")
    ui.split_dist = L(gear_split:Slider("Split: distance to target, up to", 150, 1200, 500, "%d"), "Split: distance to target, up to", "Сплит: дистанция до цели, не больше")
    ui.split_enemies = L(gear_split:Slider("Split: enemy heroes nearby, at least", 1, 5, 1, "%d"), "Split: enemy heroes nearby, at least", "Сплит: вражеских героев рядом, не меньше",
        "Living enemy heroes within 900 of Brewmaster, the target included.",
        "Живые вражеские герои в радиусе 900 от Brewmaster, считая цель.")
    ui.split_target_hp = L(gear_split:Slider("Split: target HP at or below, %", 1, 100, 100, "%d"), "Split: target HP at or below, %", "Сплит: HP цели не выше, %",
        "100 - with any health.",
        "100 — при любом здоровье.")
    ui.split_my_hp = L(gear_split:Slider("Split: my HP at or below, %", 1, 100, 100, "%d"), "Split: my HP at or below, %", "Сплит: моё HP не выше, %",
        "100 - with any health. The emergency Primal Split (Auto Usage) is a separate rule and works without the combo key.",
        "100 — при любом здоровье. Аварийный Primal Split («Авто-использование») — отдельное правило, он работает и без клавиши комбо.")

    -- Версия 1.10: Hit & Run. Пункты — по образцу встроенного скрипта чита (gui.json: Brewmaster/Extra Settings/
    -- Hit & Run: Move Style, Keep Distance, Minimal Distance to Move, Cant Attack); поведение написано заново.
    ui.hr_enabled = icon(L(g_hero:Switch("Hit & Run", true), "Hit & Run", "Hit & Run",
        "In the combo: between a hit and the next attack the hero takes a step (to the enemy or to the cursor) instead of standing through the rest of the attack animation.",
        "В комбо: между ударом и следующей атакой герой делает шаг (к врагу или к курсору), а не достаивает анимацию удара."),
        item_icon("item_phase_boots"))
    local gear_hr = gear(ui.hr_enabled, "Hit & Run settings", "Настройки Hit & Run", FA.gear, g_hero)
    ui.hr_style = combo(gear_hr, "Hit & Run: step", OPTS.hr_style, 0, "Hit & Run: куда шагать",
        "To enemy: the hero closes in on the target. To cursor: the hero walks to the cursor and turns back in time for the next attack.",
        "К врагу: герой подходит к цели вплотную. К курсору: герой идёт к курсору и возвращается к моменту следующей атаки.")
    ui.hr_keep = L(gear_hr:Slider("Hit & Run: keep inside attack range by", 0, 150, 50, "%d"), "Hit & Run: keep inside attack range by", "Hit & Run: запас дальности атаки",
        "Step 'To enemy': the hero closes in until the target is this deep inside his attack range, so a target that starts moving is not lost at once.",
        "Шаг «К врагу»: герой подходит, пока цель не окажется на столько глубже края его дальности атаки, — чтобы не потерять её, как только она сдвинется.")
    ui.hr_min_move = L(gear_hr:Slider("Hit & Run: minimal step", 0, 200, 25, "%d"), "Hit & Run: minimal step", "Hit & Run: минимальный шаг",
        "Shorter steps are not made: the hero just keeps attacking.",
        "Шаги короче не делаются: герой просто продолжает бить.")
    ui.hr_delay = L(gear_hr:Slider("Hit & Run: delay after the hit, ms", 0, 300, 60, "%d"), "Hit & Run: delay after the hit, ms", "Hit & Run: задержка после удара, мс",
        "Reserve between the calculated moment of the hit and the step. Increase it if the hero starts a swing and cancels it without hitting.",
        "Запас между расчётным моментом удара и шагом. Увеличьте, если герой замахивается и срывает удар, не нанеся его.")
    ui.hr_cant = combo(gear_hr, "Hit & Run: if the hero can't attack", OPTS.hr_cant, 0, "Hit & Run: если герой не может атаковать",
        "The hero is disarmed or the target cannot be attacked (ethereal form).",
        "Герой обезоружен или цель нельзя атаковать (эфирная форма).")
end
ui.target_mode = icon(combo(g_hero, "Target", OPTS.target, 0, "Цель",
    "Enemy hero nearest to the cursor or to Brewmaster (to a brewling during Primal Split).",
    "Ближайший вражеский герой к курсору или к самому Brewmaster (во время Primal Split — к брюлингу)."), FA.crosshairs)
local gear_target = gear(ui.target_mode, "Target search", "Поиск цели")
ui.cursor_radius = L(gear_target:Slider("Cursor search radius", 100, 1500, 600, "%d"), "Cursor search radius", "Радиус поиска у курсора")
ui.hero_radius = L(gear_target:Slider("Hero search radius", 300, 3000, 1500, "%d"), "Hero search radius", "Радиус поиска у героя")
ui.clap_key = icon(L(g_hero:Bind("Clap-only key", NO_KEY), "Clap-only key", "Клавиша «только Clap»",
    "While held: only Thunder Clap by the rules above, without items and Cinder Brew.",
    "Пока зажата: только Thunder Clap по правилам выше, без предметов и Cinder Brew."), spell_icon(AB.clap))
local gear_clap = gear(ui.clap_key, "Thunder Clap settings", "Настройки Thunder Clap")
ui.clap_radius = L(gear_clap:Slider("Thunder Clap radius", 200, 800, 400, "%d"), "Thunder Clap radius", "Радиус Thunder Clap",
    "Thunder Clap radius: 400 in game data. Increase it if you have an area-of-effect bonus.",
    "Радиус Thunder Clap: 400 по данным игры. Увеличьте, если есть бонус к области действия.")
ui.clap_min = L(gear_clap:Slider("Heroes needed", 1, 5, 1, "%d"), "Heroes needed", "Нужно героев",
    "Cast Thunder Clap only when at least this many enemy heroes are in radius. Never waits for more heroes than are nearby.",
    "Нажимать Thunder Clap, только когда в радиусе не меньше стольких вражеских героев. Не ждёт больше героев, чем есть рядом.")
ui.clap_step = L(gear_clap:Switch("Step to hit more heroes", true), "Step to hit more heroes", "Подшагивать, чтобы задеть больше",
    "Before clapping, step to the centre of the enemy group if that hits more heroes (waits up to 0.7 s).",
    "Перед Clap подшагнуть к центру группы врагов, если оттуда заденет больше героев (ждёт не дольше 0,7 с).")

-- Остальные группы создаются в блоке: шестерёнки, строки-заголовки и списки элементов нужны только здесь,
-- а у главной функции Lua предел в 200 локальных переменных.
do
    -- Элементы списков с картинками: { подпись (она же id), путь картинки, включён по умолчанию }
    local item_entries, neutral_entries, breaker_entries = {}, {}, {}
    -- Чем можно сбивать Linken's Sphere: любой направленный предмет из ITEMS; по умолчанию — недорогие по кулдауну
    local BREAKERS_DEFAULT = { ["Urn of Shadows"] = true, ["Spirit Vessel"] = true, ["Diffusal Blade"] = true, ["Disperser"] = true, ["Dagon"] = true }
    for _, def in ipairs(ITEMS) do
        local image = item_icon(def.names[#def.names])
        local list = def.neutral and neutral_entries or item_entries
        list[#list + 1] = { def.label, image, def.default }
        if def.kind == "target" then
            breaker_entries[#breaker_entries + 1] = { def.label, image, BREAKERS_DEFAULT[def.label] == true }
        end
    end

    local pierce_entries = {}
    for i, def in ipairs(PIERCE_ITEMS) do
        pierce_entries[i] = { def.label, item_icon(def.name), true }
    end

    -- ===== группа «Auto Usage» =====
    ui.em_enabled = icon(L(G.auto:Switch("Emergency Primal Split", true), "Emergency Primal Split", "Аварийный Primal Split",
        "Cast Primal Split automatically in danger. Works without the combo key.",
        "Автоматически нажимать Primal Split в опасности. Работает без клавиши комбо."), spell_icon(AB.split))
    local gear_em = gear(ui.em_enabled, "Emergency settings", "Условия срабатывания")
    ui.em_hp = L(gear_em:Slider("HP below, %", 5, 80, 25, "%d"), "HP below, %", "HP ниже, %",
        "Trigger when health is below this value and the hero is taking damage.",
        "Сработать, когда здоровье ниже этого значения и герой получает урон.")
    ui.em_burst = L(gear_em:Slider("Burst per second, % of max HP", 0, 80, 0, "%d"), "Burst per second, % of max HP", "Урон за секунду, % от макс. HP",
        "Trigger when damage taken in about a second reaches this share of max health. 0 — off.",
        "Сработать, когда урон примерно за секунду достигает этой доли максимального здоровья. 0 — выключено.")
    ui.em_heroes = L(gear_em:Switch("Only with enemy heroes nearby", true), "Only with enemy heroes nearby", "Только если рядом вражеские герои",
        "Do not spend the ultimate on creeps, towers or Roshan.",
        "Не тратить ульту на крипов, башни и Рошана.")
    ui.em_projectile = L(gear_em:Switch("Dodge ability projectile", false), "Dodge ability projectile", "Уходить от снаряда способности",
        "Experimental: split when an enemy ability projectile is flying at the hero and there is time to finish the cast.",
        "Экспериментально: уходить в ульту, когда в героя летит снаряд вражеской способности и хватает времени на каст.")
    -- Версия 1.11: Primal Split ради сбития TP
    ui.tp_split = icon(combo(G.auto, "Primal Split to cancel TP", OPTS.tp_split, 1, "Primal Split ради сбития TP",
        "An enemy hero starts a Town Portal Scroll: the script calculates whether the brewlings have time to appear and cancel it with the boulder (Earth) or Cyclone (Storm) before the teleport ends, and only then casts Primal Split.",
        "Вражеский герой начал телепорт: скрипт считает, успеют ли брюлинги появиться и сбить его камнем (Earth) или Cyclone (Storm) до конца телепорта, и только тогда нажимает Primal Split."), item_icon(TP_ITEM))
    local gear_tp = gear(ui.tp_split, "TP split settings", "Расчёт времени")
    ui.tp_reserve = L(gear_tp:Slider("TP split: time reserve, ms", 0, 800, 250, "%d"), "TP split: time reserve, ms", "Сплит на TP: запас времени, мс",
        "Added to the calculated time: cast of Primal Split 0.55 s, appearance of the brewlings 0.6 s, their reaction 0.15 s, cast of the ability and flight of the boulder. Covers ping. Increase it if the ultimate is spent and the teleport still completes.",
        "Прибавляется к расчётному времени: каст Primal Split 0.55 с, появление брюлингов 0.6 с, их реакция 0.15 с, замах способности и полёт камня. Покрывает пинг. Увеличьте, если ульта потрачена, а телепорт всё равно прошёл.")
    ui.clap_auto = icon(L(G.auto:Switch("Auto Clap without key", false), "Auto Clap without key", "Авто-Clap без клавиши",
        "Cast Thunder Clap by itself when enough enemy heroes are in radius. Does not break invisibility.",
        "Нажимать Thunder Clap самому, когда в радиусе достаточно вражеских героев. Из невидимости не выходит."), spell_icon(AB.clap))
    local gear_auto_clap = gear(ui.clap_auto, "Auto Clap settings", "Настройки авто-Clap")
    ui.clap_auto_min = L(gear_auto_clap:Slider("Auto Clap: heroes in radius", 1, 5, 2, "%d"), "Auto Clap: heroes in radius", "Авто-Clap: героев в радиусе")
    -- Килл-стил по умолчанию выключен: у чита есть свой общий Kill Stealer, он работает и без скрипта героя.
    ui.ks_clap = icon(L(G.auto:Switch("Kill steal with Thunder Clap", false), "Kill steal with Thunder Clap", "Добивать через Thunder Clap",
        "Casts Thunder Clap without the key when it kills an enemy hero in radius. Damage is taken by level from the game data, talents are not counted.",
        "Нажимает Thunder Clap без клавиши, когда он добивает вражеского героя в радиусе. Урон берётся по уровню из данных игры, таланты не учитываются."), spell_icon(AB.clap))
    local gear_ks = gear(ui.ks_clap, "Kill steal settings", "Настройки килл-стила")
    ui.ks_margin = L(gear_ks:Slider("Safety margin, HP", 0, 200, 30, "%d"), "Safety margin, HP", "Запас, HP",
        "The enemy must have this much less health than the estimated damage.",
        "На столько здоровья у врага должно быть меньше расчётного урона.")

    -- ===== группа «Items Settings» =====
    local items_row = row(G.items, "Items Usage", "Использование предметов", item_icon("item_blink"))
    local gear_items = gear(items_row, "Items Usage", "Использование предметов", FA.bars, G.items)
    ui.items = L(icon_list(gear_items, "Items", item_entries), "Items", "Предметы")
    ui.neutral = L(icon_list(gear_items, "Neutral items", neutral_entries), "Neutral items", "Нейтральные предметы",
        "Used by the general rule: target in range - use. Their effects are not described in the game data.",
        "Применяются по общему правилу: цель в дальности — применить. Что делает каждый, данные игры не описывают.")
    ui.blink_min = L(gear_items:Slider("Blink if farther than", 300, 1200, 500, "%d"), "Blink if farther than", "Blink, если цель дальше")
    ui.blink_gap = L(gear_items:Slider("Blink: distance to target", 0, 600, 120, "%d"), "Blink: distance to target", "Blink: расстояние до цели",
        "How far from the target the hero lands after Blink.",
        "На каком расстоянии от цели герой окажется после Blink.")

    local team_row = row(G.items, "Support Settings", "Командные предметы", item_icon("item_mekansm"))
    local gear_team = gear(team_row, "Support Settings", "Командные предметы", FA.bars, G.items)
    ui.team_auto = L(gear_team:Switch("Use without combo key", false), "Use without combo key", "Применять без клавиши комбо",
        "Off: team items are used only while the combo key is held.",
        "Выключено: командные предметы применяются, только пока зажата клавиша комбо.")
    ui.team = {}
    for i, def in ipairs(TEAM_ITEMS) do
        local name = def.label .. ": allies nearby"
        ui.team[i] = icon(L(gear_team:Slider(name, 0, 5, def.default, "%d"), name, def.label .. ": союзников рядом",
            "Allied heroes within the item radius, yourself included. 0 - do not use. An enemy hero must be near; healing items also need a wounded ally.",
            "Союзных героев в радиусе предмета, считая себя. 0 — не использовать. Рядом должен быть вражеский герой; лечащим предметам нужен ещё и раненый союзник."),
            item_icon(def.name))
    end

    local cond_row = row(G.items, "Items Conditions", "Условия предметов", FA.wrench)
    local gear_cond = gear(cond_row, "Items Conditions", "Условия предметов", FA.bars, G.items)
    ui.cond_invis = icon(L(gear_cond:Switch("Invisible: only attack", true), "Invisible: only attack", "В невидимости только атаковать",
        "While the hero is invisible the combo casts nothing and only attacks, so the first hit comes out of invisibility.",
        "Пока герой невидим, комбо ничего не применяет и только атакует — первый удар наносится из невидимости."), FA.eye)
    ui.cond_satanic = icon(L(gear_cond:Slider("Satanic: HP below, %", 5, 100, 25, "%d"), "Satanic: HP below, %", "Satanic: HP ниже, %"), item_icon("item_satanic"))
    ui.cond_bloodstone = icon(L(gear_cond:Slider("Bloodstone: HP below, %", 5, 100, 25, "%d"), "Bloodstone: HP below, %", "Bloodstone: HP ниже, %"),
        item_icon("item_bloodstone"))
    ui.cond_soul_ring = icon(L(gear_cond:Slider("Soul Ring: HP above, %", 0, 95, 30, "%d"), "Soul Ring: HP above, %", "Soul Ring: HP выше, %",
        "Soul Ring costs health: it is used only above this HP and while Cinder Brew or Thunder Clap is available.",
        "Soul Ring тратит здоровье: применяется только выше этого HP и пока доступен Cinder Brew или Thunder Clap."), item_icon("item_soul_ring"))
    ui.cond_stun = L(icon_list(gear_cond, "Use on disabled target", {
        { "Orchid", item_icon("item_orchid"), false },
        { "Bloodthorn", item_icon("item_bloodthorn"), true },
    }), "Use on disabled target", "Применять по оглушённой цели",
        "Unchecked items wait until the stun or hex on the target ends.",
        "Неотмеченные предметы ждут, пока с цели спадёт оглушение или хекс.")

    ui.linkens_mode = icon(combo(G.items, "Linken's Sphere", OPTS.linkens, 2, "Linken's Sphere",
        "What to do when the target is protected by Linken's Sphere. Break it first: spend an item from the list below, then use the disables.",
        "Что делать, если цель под Linken's Sphere. Сначала сбить: потратить предмет из списка ниже, затем применять дизейблы."), item_icon("item_sphere"))
    local gear_linkens = gear(ui.linkens_mode, "Linkbreaker Items", "Сбитие Линки", FA.bars)
    ui.linkens_breakers = L(icon_list(gear_linkens, "Linken's breakers", breaker_entries), "Linken's breakers", "Чем сбивать Linken's",
        "Targeted items that may be spent on breaking Linken's Sphere. The item must also be enabled in Items.",
        "Направленные предметы, которые можно потратить на снятие Linken's Sphere. Предмет должен быть включён и в списке «Предметы».")

    -- ===== группа «Drawing» =====
    ui.ov_clap = icon(L(G.overlay:Switch("Thunder Clap radius", true), "Thunder Clap radius", "Радиус Thunder Clap"), spell_icon(AB.clap))
    ui.ov_stance = icon(L(G.overlay:Switch("Current stance", true), "Current stance", "Текущая стойка"), spell_icon(AB.brawler))
    ui.ov_timer = icon(L(G.overlay:Switch("Primal Split timer", true), "Primal Split timer", "Таймер Primal Split"), spell_icon(AB.split))
    ui.ov_target = icon(L(G.overlay:Switch("Target marker", true), "Target marker", "Маркер цели"), FA.crosshairs)
    ui.ov_cooldowns = icon(L(G.overlay:Switch("Brewling cooldowns", true), "Brewling cooldowns", "Кулдауны брюлингов"), FA.clock)
    local gear_cd = gear(ui.ov_cooldowns, "Cooldown icons", "Иконки кулдаунов")
    ui.ov_cd_size = L(gear_cd:Slider("Cooldown icon size", 16, 48, 30, "%d"), "Cooldown icon size", "Размер иконок кулдаунов")
    ui.ov_cd_offset = L(gear_cd:Slider("Cooldowns: Y offset", -150, 150, 55, "%d"), "Cooldowns: Y offset", "Кулдауны: смещение по Y")
    -- версия 1.8: кто отдал последний приказ
    ui.ov_source = icon(L(G.overlay:Switch("Order source", true), "Order source", "Источник приказа",
        "For 4 seconds the top of the screen shows which module of the script gave the last order. If the hero acts and there is no 'Script:' line, the order did not come from this script.",
        "Вверху экрана 4 секунды видно, какой модуль скрипта отдал последний приказ. Если герой действует, а строки «Скрипт:» нет — приказ отдал не этот скрипт."), FA.list)
    local gear_source = gear(ui.ov_source, "Order source settings", "Настройки источника приказа")
    ui.ov_source_other = L(gear_source:Switch("Show orders not from the script", true), "Show orders not from the script", "Показывать приказы не от скрипта",
        "A second line: the last order for the hero or a brewling given by hand, by another script (with its signature) or by a built-in module of the cheat. Orders that the cheat does not pass to scripts are not visible.",
        "Вторая строка: последний приказ герою или брюлингу, отданный вручную, другим скриптом (с его подписью) или встроенным модулем чита. Приказы, которые чит не показывает скриптам, сюда не попадают.")
    ui.ov_source_y = L(gear_source:Slider("Order source: Y position", 40, 900, 210, "%d"), "Order source: Y position", "Источник приказа: положение по Y")
    -- версия 1.7: метки ВКЛ/ВЫКЛ над способностями на панели игры
    ui.pn_mode = icon(combo(G.overlay, "Ability toggles", OPTS.panel, 1, "Переключатели способностей",
        "On/off marks above the abilities: which of them the script uses by itself. Click a mark to toggle; the mark above Drunken Brawler switches auto stance. If the game HUD panel is not found, a separate strip of icons is drawn.",
        "Метки ВКЛ/ВЫКЛ над способностями: какие из них скрипт применяет сам. Клик по метке переключает; метка над Drunken Brawler включает и выключает авто-стойки. Если панель игры не нашлась, рисуется отдельная полоса значков."), FA.list)
    local gear_panel = gear(ui.pn_mode, "Toggle marks", "Метки переключателей")
    -- Версия 1.19: такие же метки на предметах инвентаря и на нейтральном предмете
    ui.pn_items = icon(L(G.overlay:Switch("Item toggles", true), "Item toggles", "Переключатели предметов",
        "ON/OFF marks on the inventory slots and on the neutral item slot of the game HUD: a click takes the item out of the combo or puts it back. These are the same switches as the 'Items' and 'Neutral items' lists and Blink in 'Combo order'. Items the combo does not use get no mark.",
        "Метки ВКЛ/ВЫКЛ на слотах инвентаря и на слоте нейтрального предмета в HUD игры: клик убирает предмет из комбо или возвращает. Это те же переключатели, что списки «Предметы», «Нейтральные предметы» и Blink в «Порядке комбо». У предметов, которые комбо не применяет, метки нет."), FA.check)
    ui.pn_item_offset = L(gear_panel:Slider("Item marks: Y offset", -80, 80, 0, "%d"), "Item marks: Y offset", "Метки предметов: смещение по Y",
        "The mark sits at the top edge of the item slot. A negative value moves it up, above the slot.",
        "Метка стоит у верхнего края слота предмета. Отрицательное значение поднимает её выше слота.")
    ui.pn_click = L(gear_panel:Switch("Toggle by click", true), "Toggle by click", "Переключать кликом",
        "Off: the marks only show the state, a click on them goes to the game as usual.",
        "Выключено: метки только показывают состояние, клик по ним уходит в игру как обычно.")
    ui.pn_scale = L(gear_panel:Slider("Marks: size, %", 60, 200, 100, "%d"), "Marks: size, %", "Метки: размер, %")
    ui.pn_offset = L(gear_panel:Slider("Marks: Y offset", -150, 150, 0, "%d"), "Marks: Y offset", "Метки: смещение по Y",
        "Moves the marks up (negative) or down relative to the ability icons.",
        "Сдвигает метки вверх (отрицательное значение) или вниз относительно значков способностей.")
    ui.pn_strip_x = L(gear_panel:Slider("Strip: X offset", -1500, 1500, 0, "%d"), "Strip: X offset", "Полоса: смещение по X")
    ui.pn_strip_y = L(gear_panel:Slider("Strip: Y offset", -900, 300, 0, "%d"), "Strip: Y offset", "Полоса: смещение по Y",
        "The separate strip is drawn in the lower part of the screen, centred; these offsets move it.",
        "Отдельная полоса рисуется в нижней части экрана по центру; эти смещения её двигают.")

    -- ===== вкладка «Primal Split», группа «Primals Abilities» =====
    menu_parts.current = "split"
    ui.sp_enabled = icon(L(G.split:Switch("Control brewlings", true), "Control brewlings", "Управлять брюлингами"), FA.users)
    local gear_control = gear(ui.sp_enabled, "Control settings", "Настройки управления")
    ui.sp_auto = L(gear_control:Switch("Act without combo key", false), "Act without combo key", "Действовать без клавиши комбо",
        "Brewlings attack the target and use abilities on it by themselves, without holding the combo key.",
        "Брюлинги атакуют цель и применяют по ней способности сами, без зажатой клавиши комбо.")
    ui.sp_react = L(gear_control:Switch("Auto reactions (interrupt, dispel)", true), "Auto reactions (interrupt, dispel)", "Авто-реакции (сбить каст, диспел)",
        "Interrupt casts with the boulder and dispel buffs automatically, with no key and no chosen target.",
        "Сбивать касты камнем и снимать баффы диспелом автоматически, без клавиши и без выбранной цели.")
    -- Версия 1.16: долгие замахи сбиваются так же, как канальные способности
    ui.sp_interrupt_casts = L(gear_control:Switch("Interrupt long casts", true), "Interrupt long casts", "Сбивать долгие замахи",
        "Abilities with a cast time of 0.8 s or more (Requiem of Souls, Assassinate, Epicenter and others) are interrupted like channelled ones: with the boulder, or with Cyclone if the boulder is unavailable.",
        "Способности с замахом от 0.8 с (Requiem of Souls, Assassinate, Epicenter и другие) сбиваются так же, как канальные: камнем, а если он недоступен — Cyclone.")
    -- Версия 1.18: приказы разным брюлингам уходят в одном тике, а не по одному с общей паузой
    ui.sp_parallel = L(gear_control:Switch("Brewlings act at the same time", true), "Brewlings act at the same time", "Брюлинги действуют одновременно",
        "Each brewling gets its order in the same tick: the boulder, Fire Pull and Cyclone start together. Off - one order per 'Order delay' for all brewlings, as before 1.18.",
        "Каждый брюлинг получает свой приказ в одном тике: камень, Fire Pull и Cyclone уходят вместе. Выкл — один приказ за «Паузу между приказами» на всех брюлингов, как до 1.18.")
    -- версия 1.7: общий переключатель на каждую способность брюлингов (он же — метка на панели способностей)
    ui.sp_abilities = L(icon_list(G.split, "Used abilities", {
        { "Hurl Boulder", spell_icon(AB.boulder), true },
        { "Dispel Magic", spell_icon(AB.dispel), true },
        { "Cyclone", spell_icon(AB.cyclone), true },
        { "Wind Walk", spell_icon(AB.wind_walk), true },
        { "Fire Pull", spell_icon(AB.pull), true },       -- версия 1.17
    }), "Used abilities", "Используемые способности",
        "Abilities the brewlings use by themselves: in the combo, in auto reactions and when retreating. Unchecked ones are cast only by their own keys. When exactly each one is used is set below.",
        "Способности, которые брюлинги применяют сами: в комбо, в авто-реакциях и при отходе. Неотмеченные применяются только своими клавишами. Когда именно применять каждую, настраивается ниже.")

    local earth_row = row(G.split, "Earth", "Earth", spell_icon(AB.boulder))
    local gear_earth = gear(earth_row, "Earth: Hurl Boulder", "Earth: Hurl Boulder", FA.gear, G.split)
    ui.sp_boulder_channel = L(gear_earth:Switch("Earth: interrupt channeling", true), "Earth: interrupt channeling", "Earth: сбивать канальные способности")
    ui.sp_boulder_tp = L(gear_earth:Switch("Earth: interrupt TP", true), "Earth: interrupt TP", "Earth: сбивать TP")
    ui.sp_boulder_stun = L(gear_earth:Switch("Earth: stun combo target", true), "Earth: stun combo target", "Earth: оглушать цель комбо")
    -- версия 1.18: по умолчанию выключено — пока камень берёгся, цель комбо оставалась без стана
    ui.sp_boulder_reserve = L(gear_earth:Switch("Earth: keep boulder for TP", false), "Earth: keep boulder for TP", "Earth: беречь камень под TP",
        "Do not spend the boulder on stunning the target while an enemy nearby has a ready TP scroll and low health - but only when Storm has no Cyclone ready to interrupt that teleport instead. Otherwise the boulder is thrown on cooldown.",
        "Не тратить камень на стан цели, пока рядом есть враг с готовым свитком TP и малым здоровьем, — но только когда у Storm не готов Cyclone, чтобы сбить этот телепорт вместо камня. Иначе камень летит по кулдауну.")
    ui.sp_reserve_hp = L(gear_earth:Slider("Keep boulder: enemy HP below, %", 10, 100, 50, "%d"), "Keep boulder: enemy HP below, %", "Беречь камень: HP врага ниже, %",
        "An enemy with a ready TP counts as likely to flee when its health is below this value. 100 — any enemy with a ready TP.",
        "Враг с готовым TP считается готовым сбежать, когда его здоровье ниже этого значения. 100 — любой враг с готовым TP.")
    -- Версия 1.18
    ui.sp_boulder_walk = L(gear_earth:Slider("Earth: walk to throw the boulder, up to", 0, 800, 400, "%d"), "Earth: walk to throw the boulder, up to", "Earth: подходить для камня, не дальше",
        "Hurl Boulder has a range of 800. When the combo target is farther, the throw is ordered anyway while the target is within this extra distance: Earth walks into range and throws at once. 0 - throw only from where he stands.",
        "Дальность Hurl Boulder — 800. Если цель комбо дальше, бросок приказывается всё равно, пока цель не дальше этого запаса: Earth сам доходит до дальности и сразу бросает. 0 — бросать только с места.")

    local storm_row = row(G.split, "Storm", "Storm", spell_icon(AB.cyclone))
    local gear_storm = gear(storm_row, "Storm: abilities", "Storm: способности", FA.gear, G.split)
    ui.sp_cyclone_interrupt = icon(L(gear_storm:Switch("Storm: Cyclone interrupts casts", true), "Storm: Cyclone interrupts casts", "Storm: сбивать касты через Cyclone",
        "If the boulder is unavailable, Storm interrupts a channel, a long cast or TP with Cyclone.",
        "Если камень недоступен, Storm сбивает канальную способность, долгий замах или TP через Cyclone."), spell_icon(AB.cyclone))
    ui.sp_cyclone = icon(combo(gear_storm, "Storm: Cyclone", OPTS.cyclone, 1, "Storm: Cyclone",
        "Cyclone makes its target invulnerable, so by default it is thrown at another enemy nearby.",
        "Cyclone делает цель неуязвимой, поэтому по умолчанию кидается в другого врага рядом."), spell_icon(AB.cyclone))
    ui.sp_cyclone_focus = icon(combo(gear_storm, "Storm: Cyclone on the attacked hero", OPTS.cyclone_focus, 2, "Storm: Cyclone по герою, которого бьём",
        "Cyclone makes its target invulnerable. May Storm lift the hero that Brewmaster or the brewlings are attacking in order to cancel his cast.",
        "Cyclone делает цель неуязвимой. Можно ли поднимать героя, которого бьют Brewmaster или брюлинги, чтобы сбить ему каст."), spell_icon(AB.cyclone))
    -- Версия 1.19: спасение союзника из Chronosphere
    ui.sp_cyclone_chrono = icon(L(gear_storm:Switch("Storm: Cyclone on Faceless Void in Chronosphere", true), "Storm: Cyclone on Faceless Void in Chronosphere", "Storm: Cyclone по Faceless Void в куполе",
        "When an enemy Faceless Void catches an allied hero or one of the brewlings in Chronosphere, Storm lifts Void with Cyclone so that he cannot attack inside it. Works without the combo key while Cyclone is checked in 'Used abilities'. Storm walks into range (see the slider below) only around the sphere, never through it.",
        "Когда вражеский Faceless Void накрыл Chronosphere союзного героя или нашего брюлинга, Storm поднимает Void в Cyclone — бить в куполе тот не сможет. Работает без клавиши комбо, пока Cyclone отмечен в «Используемых способностях». На дальность Storm подходит (см. слайдер ниже) только в обход купола, не через него."), spell_icon(AB.cyclone))
    ui.sp_dispel_summons = icon(L(gear_storm:Switch("Storm: Dispel Magic on summons", true), "Storm: Dispel Magic on summons", "Storm: Dispel Magic по призванным",
        "Dispel Magic on enemy summoned units - 1000 damage to them by game data: treants, wolves, eidolons, spiderlings, golem, familiars and others.",
        "Dispel Magic по вражеским призванным существам — по данным игры 1000 урона по ним: тренты, волки, эйдолоны, паучки, голем, фамильяры и другие."), spell_icon(AB.dispel))
    ui.sp_summons_min = L(gear_storm:Slider("Storm: summons in the area, at least", 1, 6, 1, "%d"), "Storm: summons in the area, at least", "Storm: призванных в области, не меньше")
    -- Версия 1.16
    ui.sp_cyclone_walk = L(gear_storm:Slider("Storm: walk to cast Cyclone, up to", 0, 800, 400, "%d"), "Storm: walk to cast Cyclone, up to", "Storm: подходить для Cyclone, не дальше",
        "Cyclone has a range of 600. Storm walks this much closer when the hero to lift (another enemy next to the combo target, or an enemy whose cast must be interrupted) is out of range. 0 - cast only from where he stands.",
        "Дальность Cyclone — 600. Storm подходит на столько ближе, если герой, которого нужно поднять (другой враг рядом с целью комбо или враг, которому сбивают каст), вне дальности. 0 — кидать только с места.")
    ui.sp_dispel_keep = icon(L(gear_storm:Switch("Storm: do not dispel own Cyclone", true), "Storm: do not dispel own Cyclone", "Storm: не снимать свой Cyclone",
        "Dispel Magic drops a hero lifted by Cyclone. Storm does not cast it while a lifted enemy would be inside its area.",
        "Dispel Magic опускает героя, поднятого Cyclone. Storm не кидает его, пока в область попадает поднятый враг."), spell_icon(AB.dispel))
    ui.sp_dispel_ghost = icon(L(gear_storm:Switch("Storm: dispel Ghost form", true), "Storm: dispel Ghost form", "Storm: снимать Ghost-форму",
        "Dispel Magic on an enemy that is immune to attacks (Ghost Scepter and similar).",
        "Dispel Magic по врагу, неуязвимому к атакам (Ghost Scepter и подобное)."), spell_icon(AB.dispel))
    ui.sp_dispel_buffs = icon(L(gear_storm:Switch("Storm: dispel buffs", true), "Storm: dispel buffs", "Storm: снимать баффы",
        "Dispel Magic on an enemy with a temporary buff that a basic dispel removes (by game data).",
        "Dispel Magic по врагу с временным баффом, который снимается обычным диспелом (по данным игры)."), spell_icon(AB.dispel))
    ui.sp_dispel_ally = icon(combo(gear_storm, "Storm: dispel allies", OPTS.dispel_ally, 1, "Storm: развеивать с союзников",
        "Dispel Magic on an allied hero with an enemy debuff that a basic dispel removes.",
        "Dispel Magic по союзному герою с вражеским дебаффом, который снимает обычное развеивание."), spell_icon(AB.dispel))
    -- Версия 1.14: был переключатель «Storm: Wind Walk» (только догнать цель); теперь список с ударом из невидимости
    ui.sp_wind_walk = icon(combo(gear_storm, "Storm: Wind Walk in combo", OPTS.wind_walk, 2, "Storm: Wind Walk в комбо",
        "Strike from invisibility: Storm casts Wind Walk whenever it is ready, waits 0.6 s for the invisibility to set in and then attacks the combo target - that attack deals bonus damage. To reach a far target: only when the target is beyond attack range.",
        "Удар из невидимости: Storm применяет Wind Walk, как только тот готов, ждёт 0.6 с, пока наступит невидимость, и атакует цель комбо — этот удар идёт с прибавкой урона. Догнать далёкую цель: только когда цель дальше дальности атаки."), spell_icon(AB.wind_walk))

    -- Версия 1.12: Linken's Sphere и способности брюлингов
    ui.sp_linkens = icon(combo(G.split, "Brewlings: Linken's Sphere", OPTS.sp_linkens, 2, "Брюлинги: Linken's Sphere",
        "An enemy protected by Linken's Sphere. By default Storm throws Cyclone into it - the sphere absorbs it - and Earth throws the boulder so that it lands right after. Cyclone is spent on the sphere only when the boulder is ready to follow.",
        "Враг под Linken's Sphere. По умолчанию Storm кидает в него Cyclone — сфера его поглощает, — а Earth бросает камень так, чтобы тот прилетел сразу после. Cyclone тратится на сферу, только если следом готов камень."), item_icon("item_sphere"))
    ui.sp_pull = icon(combo(G.split, "Fire: Pull target", OPTS.pull, 5, "Fire: тянуть цель",
        "Where Fire pulls the combo target. Smart: under an allied tower nearby, else to an allied hero nearby, else away from the other enemies, else towards the nearest allied tower. Off: the combo target is not pulled; saving allies and breaking Dream Coil still work. Fire Pull as a whole is switched in 'Used abilities'.",
        "Куда Fire тянет цель комбо. «Умно»: под свою башню рядом, иначе к союзному герою рядом, иначе прочь от остальных врагов, иначе в сторону ближайшей своей башни. «Выкл»: цель комбо не тянуть; сейв союзника и Dream Coil при этом работают. Целиком Fire Pull выключается в «Используемых способностях»."), spell_icon(AB.pull))
    -- Версия 1.13: настройки Fire Pull
    local gear_fire = gear(ui.sp_pull, "Fire: Pull settings", "Fire: настройки Pull", FA.gear, G.split)
    -- Версия 1.18: на что рывок уходит первым и с какого расстояния Fire за ним бежит
    ui.sp_pull_first = icon(combo(gear_fire, "Fire Pull: what first", OPTS.pull_first, 0, "Fire Pull: что сначала",
        "Combo target: while the combo target can be pulled and is within 900 of Fire, the pull goes to it, and allies are saved only when it cannot be pulled. Ally save: an ally in danger is pulled first, as before 1.18.",
        "Цель комбо: пока цель комбо можно тянуть и она не дальше 900 от Fire, рывок идёт в неё, а союзников Fire спасает, только когда тянуть цель нельзя. Спасение союзника: сначала рывок на союзника в беде, как до 1.18."), spell_icon(AB.pull))
    ui.sp_pull_walk = L(gear_fire:Slider("Fire: run to pull, up to", 0, 1200, 600, "%d"), "Fire: run to pull, up to", "Fire: бежать для рывка, не дальше",
        "Fire Pull has a range of 150. The pull is ordered while the combo target is within this distance: Fire runs up and pulls at once, with no attack order in between. 0 - only when already next to the target.",
        "Дальность Fire Pull — 150. Рывок приказывается, пока цель комбо не дальше этого расстояния: Fire сам добегает и тянет сразу, без приказа атаки между делом. 0 — только когда уже рядом с целью.")
    ui.sp_pull_coil = icon(L(gear_fire:Switch("Fire: break Dream Coil", true), "Fire: break Dream Coil", "Fire: рвать Dream Coil",
        "An enemy leashed by the Dream Coil of an allied Puck is pulled outward from the coil centre when that takes him past the break radius: the leash snaps (stun and damage). Works without the combo key while Fire Pull is checked in 'Used abilities'.",
        "Врага на привязи Dream Coil союзного Puck Fire тянет от центра катушки наружу, если так тот окажется за радиусом обрыва: привязь рвётся (стан и урон). Работает и без клавиши комбо, пока Fire Pull отмечен в «Используемых способностях»."), spell_icon("puck_dream_coil"))
    -- Версия 1.15: сейв союзника
    ui.sp_save = icon(L(gear_fire:Switch("Fire: save allies", true), "Fire: save allies", "Fire: спасать союзников",
        "Fire Pull works on allies too. Fire drags an allied hero away from the enemies when he is low on health with an enemy hero nearby, or stunned, hexed or rooted next to an enemy. Also pulls an ally out of a delayed enemy strike. Not used on an ally who is invulnerable or leashed by an enemy Dream Coil. Works without the combo key, even when the pull direction is Off; not used when Fire Pull is unchecked in 'Used abilities'.",
        "Fire Pull действует и на своих. Fire оттаскивает союзного героя от врагов, когда у того мало здоровья и рядом вражеский герой либо он оглушён, в хексе или в корнях рядом с врагом. Вытаскивает и из-под отложенного удара врага. Не трогает союзника, который неуязвим или привязан вражеским Dream Coil. Работает без клавиши комбо, даже если направление рывка «Выкл»; не работает, если Fire Pull снят в «Используемых способностях»."), spell_icon(AB.pull))
    ui.sp_save_hp = L(gear_fire:Slider("Fire save: ally HP at or below, %", 0, 90, 35, "%d"), "Fire save: ally HP at or below, %", "Fire сейв: HP союзника не выше, %",
        "An enemy hero must also be near the ally. 0 - do not save by health.",
        "Рядом с союзником при этом должен быть вражеский герой. 0 — по здоровью не спасать.")
    -- Версия 1.16: кого ещё и когда спасать
    ui.sp_save_channel = L(gear_fire:Switch("Fire save: also a channelling ally", true), "Fire save: also a channelling ally", "Fire сейв: и читающего заклинание",
        "Also pull an ally who is channelling an ability or a Town Portal Scroll: the pull does not cancel the cast.",
        "Тянуть и союзника, который читает канальное заклинание или свиток телепорта: рывок каст не сбивает.")
    ui.sp_save_zones = L(gear_fire:Switch("Fire save: delayed enemy strikes", true), "Fire save: delayed enemy strikes", "Fire сейв: отложенные удары врага",
        "Pull an ally out of the area of a delayed enemy strike before it lands: Sun Strike, Torrent, Blood Rite, Nether Blast. Health does not matter here.",
        "Вытаскивать союзника из области отложенного удара врага, пока тот не сработал: Sun Strike, Torrent, Blood Rite, Nether Blast. Здоровье тут не важно.")
    ui.sp_save_radius = L(gear_fire:Slider("Fire save: enemy hero within", 200, 1200, 600, "%d"), "Fire save: enemy hero within", "Fire сейв: вражеский герой ближе",
        "An enemy hero must be this close to the ally.",
        "Вражеский герой должен быть не дальше этого расстояния от союзника.")
    ui.sp_save_disabled = L(gear_fire:Switch("Fire save: disabled ally", true), "Fire save: disabled ally", "Fire сейв: обездвиженный союзник",
        "Also save an ally who is stunned, hexed or rooted next to an enemy hero, when his health is at or below the threshold set below.",
        "Спасать и союзника, который оглушён, в хексе или в корнях рядом с вражеским героем, если здоровья у него не больше порога ниже.")
    ui.sp_save_disabled_hp = L(gear_fire:Slider("Fire save: disabled ally HP at or below, %", 10, 100, 75, "%d"), "Fire save: disabled ally HP at or below, %", "Fire сейв: HP обездвиженного не выше, %")
    ui.sp_save_walk = L(gear_fire:Slider("Fire save: walk to the ally, up to", 0, 800, 350, "%d"), "Fire save: walk to the ally, up to", "Fire сейв: идти к союзнику, не дальше",
        "Fire Pull has a range of 150. Fire walks to an ally that needs saving if he is no farther than this. 0 - only when already next to him.",
        "Дальность Fire Pull — 150. К союзнику, которого нужно спасать, Fire подходит сам, если тот не дальше этого расстояния. 0 — только когда уже рядом.")
    ui.sp_pull_auto = icon(L(gear_fire:Switch("Fire: pick the order format automatically", true), "Fire: pick the order format automatically", "Fire: подбирать формат приказа самому",
        "After each pull the script compares where the target actually went with the commanded direction and writes it to the log. If another format is selected below and the two differ by more than 30 degrees, it switches back to the format verified in the game.",
        "После каждого рывка скрипт сравнивает, куда цель сдвинулась на деле, с заданным направлением и пишет это в журнал. Если ниже выбран другой формат и они расходятся больше чем на 30°, возвращает формат, проверенный в игре."), FA.wrench)
    ui.sp_pull_format = icon(combo(gear_fire, "Fire: order format (experimental)", OPTS.pull_format, 1, "Fire: формат приказа (экспериментально)",
        "How the vector-targeted order is sent. The API documentation does not describe it. 'Vector with the target, then cast' is verified in the game (2026-12-08): the game sends a manual cast the same way. The other variants are kept in case a patch changes it.",
        "Как отдаётся приказ с векторным наведением. Документация API его не описывает. «Вектор с целью, затем каст» проверен в игре (2026-12-08): так же игра шлёт ручной каст. Остальные варианты оставлены на случай, если патч это изменит."), FA.wrench)

    -- ===== группа «Micro» =====
    ui.mc_focus = icon(combo(G.micro, "Brewlings target", OPTS.focus, 1, "Цель брюлингов",
        "Weakest enemy: during Primal Split brewlings focus the enemy hero with the least health nearby instead of the combo target.",
        "Самый слабый враг: во время Primal Split брюлинги бьют вражеского героя с наименьшим здоровьем рядом, а не цель комбо."), FA.crosshairs)
    ui.mc_tower = icon(combo(G.micro, "Enemy tower", OPTS.tower, 1, "Вражеская башня",
        "When an enemy tower shoots Storm, Fire or Void. Shift aggro: the brewling gives an attack order on an allied lane creep (or on Earth) so that the tower picks a new target, then goes back to its target. Used only while Earth or allied lane creeps are inside the tower range. Earth never leaves and takes the hits.",
        "Когда вражеская башня стреляет по Storm, Fire или Void. Переагр: брюлинг отдаёт приказ атаки по союзному линейному крипу (или по Earth), чтобы башня выбрала новую цель, и возвращается к своей цели. Работает, только пока в радиусе башни есть Earth или союзные линейные крипы. Earth не уходит и принимает выстрелы."), FA.shield)
    ui.mc_storm_kite = icon(L(G.micro:Switch("Storm: keep distance", true), "Storm: keep distance", "Storm: держать дистанцию",
        "Storm is ranged: it steps back when an enemy hero comes closer than the distance below.",
        "Storm — дальнего боя: отходит, когда вражеский герой подходит ближе дистанции ниже."), spell_icon(AB.cyclone))
    local gear_kite = gear(ui.mc_storm_kite, "Storm distance", "Дистанция Storm")
    ui.mc_storm_dist = L(gear_kite:Slider("Storm: distance", 200, 600, 350, "%d"), "Storm: distance", "Storm: дистанция")
    ui.mc_retreat_hp = icon(L(G.micro:Slider("Retreat below HP, %", 0, 60, 20, "%d"), "Retreat below HP, %", "Отходить при HP ниже, %",
        "A brewling below this health stops attacking and moves away from enemy heroes. 0 — off.",
        "Брюлинг со здоровьем ниже этого значения перестаёт атаковать и отходит от вражеских героев. 0 — выключено."), FA.exit)
    ui.mc_retreat_ww = icon(L(G.micro:Switch("Storm: Wind Walk when retreating", true), "Storm: Wind Walk when retreating", "Storm: Wind Walk при отходе"),
        spell_icon(AB.wind_walk))

    -- ===== группа «Abilities Binds» =====
    menu_parts.current = nil
    ui.key_boulder = icon(L(G.keys:Bind("Hurl Boulder", NO_KEY), "Hurl Boulder", "Hurl Boulder",
        "Earth throws the boulder at the enemy hero nearest to the cursor.",
        "Earth бросает камень во вражеского героя, ближайшего к курсору."), spell_icon(AB.boulder))
    ui.key_dispel = icon(L(G.keys:Bind("Dispel Magic", NO_KEY), "Dispel Magic", "Dispel Magic",
        "Storm casts Dispel Magic at the cursor.",
        "Storm применяет Dispel Magic в точку под курсором."), spell_icon(AB.dispel))
    ui.key_cyclone = icon(L(G.keys:Bind("Cyclone", NO_KEY), "Cyclone", "Cyclone",
        "Storm casts Cyclone on the enemy hero nearest to the cursor.",
        "Storm применяет Cyclone на вражеского героя, ближайшего к курсору."), spell_icon(AB.cyclone))
    ui.key_wind_walk = icon(L(G.keys:Bind("Wind Walk", NO_KEY), "Wind Walk", "Wind Walk"), spell_icon(AB.wind_walk))
    -- версия 1.17
    ui.key_pull = icon(L(G.keys:Bind("Fire Pull", NO_KEY), "Fire Pull", "Fire Pull",
        "Fire pulls the hero nearest to the cursor, an enemy or an ally. An enemy goes in the direction chosen in 'Fire: Pull target' (Off counts as Smart); an ally goes under an allied tower nearby, else away from the enemies.",
        "Fire тянет героя, ближайшего к курсору, — врага или союзника. Врага — в сторону из списка «Fire: тянуть цель» («Выкл» считается как «Умно»), союзника — под свою башню рядом, иначе прочь от врагов."), spell_icon(AB.pull))

    -- ===== группа «Escape Module» =====
    menu_parts.current = "escape"
    ui.esc_enabled = icon(L(G.escape:Switch("Enable escape module", true), "Enable escape module", "Включить модуль побега",
        "The toggle key switches escape mode: the chosen brewlings stop fighting and run away from enemy heroes.",
        "Клавиша включает и выключает режим побега: выбранные брюлинги перестают драться и уходят от вражеских героев."), FA.exit)
    ui.esc_key = icon(L(G.escape:Bind("Toggle key", NO_KEY), "Toggle key", "Клавиша включения"), FA.keyboard)
    ui.esc_units = L(icon_list(G.escape, "Retreating brewlings", {
        { "Earth", spell_icon(AB.boulder), true },
        { "Storm", spell_icon(AB.cyclone), true },
        { "Fire", spell_icon(AB.pull), true },
    }), "Retreating brewlings", "Кто отступает",
        "Unchecked brewlings keep fighting and cover the retreat.",
        "Неотмеченные брюлинги продолжают драться и прикрывают отход.")
    ui.esc_boulder = icon(L(G.escape:Switch("Earth: stun the chaser", true), "Earth: stun the chaser", "Earth: оглушать преследователя"), spell_icon(AB.boulder))
    -- Версия 1.16: прикрытие главного брюлинга
    ui.esc_cover = icon(L(G.escape:Switch("Others cover the main brewling", true), "Others cover the main brewling", "Остальные прикрывают главного",
        "After Primal Split the hero appears where Earth stands; without Earth - Storm, then Fire. While that brewling retreats, Storm lifts his chaser with Cyclone, and Fire carries him away with Fire Pull or drags the chaser off.",
        "После Primal Split герой появляется на месте Earth, без него — Storm, затем Fire. Пока этот брюлинг уходит, Storm поднимает его преследователя в Cyclone, а Fire уносит его рывком или оттаскивает преследователя."), FA.shield)

    -- ===== вкладка «Drunken Brawler», группа «Auto Drunken Brawler» =====
    menu_parts.current = "stance"
    ui.st_enabled = icon(L(G.stance:Switch("Auto stance", true), "Auto stance", "Авто-стойка",
        "Switch the Drunken Brawler stance by the rules below. Not during Primal Split.",
        "Переключать стойку Drunken Brawler по правилам ниже. Вне Primal Split."), spell_icon(AB.brawler))
    ui.st_toggle_key = icon(L(G.stance:Bind("Auto stance: toggle key", NO_KEY), "Auto stance: toggle key", "Авто-стойка: клавиша вкл/выкл",
        "A press turns automatic stance switching on or off. The same switch is the mark above Drunken Brawler on the game HUD.",
        "Нажатие включает или выключает автопереключение стоек. Тот же переключатель — метка над Drunken Brawler на панели игры."), FA.keyboard)
    ui.st_fast = icon(L(G.stance:Switch("Fast stance switch", true), "Fast stance switch", "Быстрое переключение стоек",
        "When the wanted stance is two presses away, both presses are sent at once instead of 0.2 s apart. The order of stances is learned from the first switches of the match.",
        "Когда до нужной стойки два нажатия, оба отдаются сразу, а не с паузой 0.2 с. Порядок стоек скрипт узнаёт по первым переключениям в матче."), FA.bolt)
    ui.st_attack = icon(combo(G.stance, "I attack", OPTS.stance, 3, "Я атакую",
        "Stance while the hero is attacking. It turns on at the attack order itself - yours, the Last Hit Helper's or the combo's.",
        "Стойка, когда герой атакует. Включается уже по самому приказу атаки — вашему, Last Hit Helper или комбо."), FA.crosshairs)
    -- Версия 1.18: стойка атаки держится между ударами; нажатие вручную ставит авто-стойку на паузу
    ui.st_attack_hold = L(G.stance:Slider("Keep the attack stance after a hit, s", 1.0, 8.0, 3.0, "%.1f"), "Keep the attack stance after a hit, s", "Держать стойку атаки после удара, с",
        "How long the 'I attack' stance stays after the last attack order or swing. Never shorter than one attack cycle, so the stance does not flip between hits. A move order of yours shortens it to one attack cycle.",
        "Сколько стойка «Я атакую» держится после последнего приказа атаки или замаха. Не меньше одного цикла атаки, чтобы стойка не прыгала между ударами. Ваш приказ движения сокращает её до одного цикла атаки.")
    ui.st_manual_pause = L(G.stance:Slider("Manual stance press pauses auto stance, s", 0, 15, 5, "%d"), "Manual stance press pauses auto stance, s", "Пауза авто-стойки после нажатия вручную, с",
        "After you press Drunken Brawler yourself, the script leaves the stance alone for this long. 0 - no pause.",
        "После того как вы сами нажали Drunken Brawler, скрипт столько секунд не трогает стойку. 0 — без паузы.")
    ui.st_attacked = icon(combo(G.stance, "I am attacked", OPTS.stance, 2, "Меня атакуют",
        "Stance while enemy heroes or a tower attack the hero.",
        "Стойка, когда героя атакуют вражеские герои или башня."), FA.shield)
    ui.st_run = icon(combo(G.stance, "Running, not attacking", OPTS.stance, 2, "Бегу и не бью",
        "Stance while the hero is running and not attacking.",
        "Стойка, когда герой бежит и не атакует."), FA.bolt)
    ui.st_idle = icon(combo(G.stance, "Standing", OPTS.stance, 0, "Стою",
        "Stance while the hero stands still.",
        "Стойка, когда герой стоит."), FA.clock)
    ui.st_tp = icon(combo(G.stance, "Teleporting", OPTS.stance, 2, "Телепортируюсь",
        "Stance while the hero channels a Town Portal Scroll. Rules 'enemy ability on me' and 'Bloodthorn' stay above it.",
        "Стойка, пока герой читает свиток телепорта. Правила «по мне применили способность» и «Bloodthorn» остаются выше."), item_icon(TP_ITEM))

    -- ===== группа «Enemy Ability» =====
    ui.st_spell = icon(combo(G.react, "Enemy ability on me", OPTS.stance, 1, "По мне применили способность",
        "Stance when an enemy uses an ability on the hero. Top priority.",
        "Стойка, когда враг применяет по герою способность. Главный приоритет."), FA.bolt)
    local gear_react = gear(ui.st_spell, "Reaction settings", "На что реагировать")
    ui.st_react_magical = L(gear_react:Switch("React: magical damage", true), "React: magical damage", "Реагировать: магический урон")
    ui.st_react_physical = L(gear_react:Switch("React: physical damage", true), "React: physical damage", "Реагировать: физический урон")
    ui.st_react_pure = L(gear_react:Switch("React: pure damage", false), "React: pure damage", "Реагировать: чистый урон")
    ui.st_react_notype = L(gear_react:Switch("React: no damage type", false), "React: no damage type", "Реагировать: без типа урона",
        "Abilities with no damage type in game data (most pure disables).",
        "Способности, у которых в данных игры нет типа урона (большинство чистых дизейблов).")
    ui.st_skillshots = L(gear_react:Switch("React to skillshots", true), "React to skillshots", "Реагировать на скиллшоты",
        "Treat a linear projectile flying along the hero's line as an ability used on the hero.",
        "Считать линейный снаряд, летящий по линии героя, способностью по герою.")
    ui.st_spell_hold = L(gear_react:Slider("Hold after ability, s", 0.5, 6.0, 2.5, "%.1f"), "Hold after ability, s", "Держать после способности, с",
        "How many seconds to keep the stance after an ability was detected.",
        "Сколько секунд держать стойку после обнаруженной способности.")
    ui.st_bloodthorn = icon(combo(G.react, "Bloodthorn used on me", OPTS.stance, 1, "По мне применили Bloodthorn",
        "Stance while the Bloodthorn effect is on the hero (attacks never miss). Always applies, not only in a duel.",
        "Стойка, пока на герое висит эффект Bloodthorn (по герою попадают всегда). Действует всегда, не только в дуэли."), item_icon(BLOODTHORN_ITEM))

    -- ===== группа «Duel» =====
    ui.st_both = icon(combo(G.duel, "Duel (attacking and attacked)", OPTS.duel, 2, "Дуэль (атакую и меня атакуют)",
        "Duel: the hero attacks and is attacked at once. By enemy items — the stance depends on the attacker's items.",
        "Дуэль: герой атакует и его атакуют одновременно. По предметам врага — стойка зависит от предметов атакующего."), FA.users)
    ui.st_duel_pierce = combo(G.duel, "Duel: evasion is pierced", OPTS.stance, 1, "Дуэль: уклонение пробивается",
        "Stance in a duel when the attacker's chance to pierce evasion is at or above the threshold.",
        "Стойка в дуэли, когда шанс пробить уклонение у атакующего не ниже порога (уклонение Storm почти бесполезно).")
    ui.st_duel_normal = combo(G.duel, "Duel: evasion works", OPTS.stance, 2, "Дуэль: уклонение работает",
        "Stance in a duel when the chance to pierce evasion is below the threshold.",
        "Стойка в дуэли, когда шанс пробить уклонение ниже порога.")
    ui.st_pierce_min = L(G.duel:Slider("Pierce chance for 'pierced', %", 1, 100, 50, "%d"), "Pierce chance for 'pierced', %", "Порог шанса пробития, %",
        "Threshold. MKB — 80%, Javelin, Mjollnir and Maelstrom — 25% each. At 50% a lone Javelin or Mjollnir keeps Storm.",
        "Порог. MKB — 80%, Javelin, Mjollnir и Maelstrom — по 25%. При пороге 50% одиночные Javelin или Mjollnir оставляют Storm.")
    ui.st_pierce_items = L(icon_list(G.duel, "Evasion pierce sources", pierce_entries), "Evasion pierce sources", "Источники пробития уклонения",
        "Which attacker items count towards the chance to pierce evasion.",
        "Какие предметы атакующего учитывать при расчёте шанса пробить уклонение.")
end

apply_language(false)

-- Отметка о загрузке: по ней в debug.log чита видно, какая версия скрипта работала в сессии.
pcall(Log.Write, "[BREW] brewmaster.lua 1.19 loaded")

ui.lang:SetCallback(function()
    local new_lang = resolve_language()
    if new_lang ~= lang then
        lang = new_lang
        apply_language(true)
    end
end, false)

---Зависимые настройки: радиусы поиска — по режиму цели, правила дуэли — по режиму дуэли.
local function apply_dependencies()
    -- Версия 1.15: вкладки Primal Split и Drunken Brawler и модуль побега гаснут по своим главным переключателям.
    -- Вкладка виджета — по началу его имени в таблице ui; главные переключатели и клавиша авто-стойки не гаснут.
    local scope_off = { split = not ui.sp_enabled:Get(), stance = not ui.st_enabled:Get(), escape = not ui.esc_enabled:Get() }
    local prefix_scope = { sp = "split", mc = "split", st = "stance", esc = "escape" }
    local masters = { [ui.sp_enabled] = true, [ui.st_enabled] = true, [ui.st_toggle_key] = true, [ui.esc_enabled] = true }
    for name, widget in pairs(ui) do
        local scope = prefix_scope[name:match("^(%a+)_") or ""]
        if scope and not masters[widget] then
            local off = scope_off[scope]
            pcall(function() widget:Disabled(off) end)
        end
    end
    for part, scope in pairs(menu_parts.scopes) do
        local off = scope_off[scope] == true
        pcall(function() part:Disabled(off) end)
    end
    local by_cursor = ui.target_mode:Get() == 0
    ui.cursor_radius:Disabled(not by_cursor)
    ui.hero_radius:Disabled(by_cursor)
    local duel_off = scope_off.stance or ui.st_both:Get() ~= 2
    ui.st_duel_pierce:Disabled(duel_off)
    ui.st_duel_normal:Disabled(duel_off)
    ui.st_pierce_min:Disabled(duel_off)
    ui.st_pierce_items:Disabled(duel_off)
end

-- Версия 1.6: скрипт выключен — меню гаснет (Disabled). Доступными остаются сам переключатель «Enabled» и настройки
-- скрипта под его шестерёнкой (язык, пауза между приказами, журнал). Гасим и группы целиком, и каждый виджет,
-- шестерёнку и строку-заголовок по отдельности: распространяется ли Disabled группы на вложенное, дока не говорит.
---@type any[]
local dimmable = { G.auto, G.items, G.overlay, G.split, G.micro, G.keys, G.escape, G.stance, G.react, G.duel }
do
    local keep_active = { [ui.enabled] = true, [ui.lang] = true, [ui.order_delay] = true, [ui.debug] = true }
    for name, widget in pairs(ui) do
        if name == "team" then
            for _, slider in ipairs(widget) do dimmable[#dimmable + 1] = slider end
        elseif not keep_active[widget] then
            dimmable[#dimmable + 1] = widget
        end
    end
    for _, part in ipairs(menu_parts) do
        if part ~= gear_general then dimmable[#dimmable + 1] = part end
    end
end

---Гасит или зажигает меню по состоянию переключателя «Enabled».
local function dim_menu()
    local off = not ui.enabled:Get()
    for _, widget in ipairs(dimmable) do
        pcall(function() widget:Disabled(off) end)
    end
    if not off then apply_dependencies() end     -- после включения возвращаем зависимые настройки в их состояние
end

ui.target_mode:SetCallback(apply_dependencies, false)
ui.st_both:SetCallback(apply_dependencies, false)
ui.sp_enabled:SetCallback(apply_dependencies, false)     -- версия 1.15: затемнение вкладок
ui.st_enabled:SetCallback(apply_dependencies, false)
ui.esc_enabled:SetCallback(apply_dependencies, false)
ui.enabled:SetCallback(dim_menu, false)
dim_menu()      -- состояние при загрузке; на forceCall не полагаемся

--#endregion

--#region Состояние -----------------------------------------------------------------------------

---@class Brewling
---@field npc CNPC
---@field kind "earth"|"storm"|"fire"|"void"|"unknown"
---@field index integer

---@class OwnedItem
---@field def BrewItem
---@field item CItem

local state = {
    ---@type CHero?
    hero = nil,
    ---@type CHero?
    last_local = nil,        -- последний Heroes.GetLocal(): имя героя проверяем только при его смене
    is_brewmaster = false,
    ---@type CHero?
    target = nil,
    next_order = 0.0,        -- раньше этого времени приказов не отдаём
    busy_until = 0.0,        -- герой в касте — не перебивать атакой
    attack_index = -1,       -- по кому последний раз отдан приказ атаки героем
    attack_time = 0.0,
    clap_step_deadline = 0.0, -- до этого времени можно подшагивать ради Thunder Clap (0 — подшаг не начат)
    em_next = 0.0,           -- следующая проверка аварийного Primal Split
    em_dodge_until = 0.0,    -- до этого времени в героя летит снаряд способности, от которого можно уйти ультой
    ---@type OwnedItem[]
    inventory = {},          -- предметы из ITEMS, которые есть у героя и включены в меню
    ---@type CItem?
    blink = nil,
    inventory_next = 0.0,    -- следующее обновление кэша инвентаря
    ---@type Brewling[]
    brewlings = {},
    next_scan = 0.0,
    split_active = false,
    split_end = 0.0,
    ---@type table<integer, number>
    unit_next = {},          -- индекс брюлинга -> время следующего приказа
    ---@type table<integer, {index: integer, time: number}>
    unit_attack = {},
    ---@type table<integer, number>
    unit_micro = {},         -- индекс брюлинга -> время следующей проверки микроконтроля
    ---@type table<integer, number>
    unit_kite = {},          -- индекс брюлинга -> время последнего шага назад (Storm)
    ---@type table<integer, number>
    unit_aggro = {},         -- индекс брюлинга -> до какого времени не повторять переагр башни
    ---@type table<integer, integer>
    unit_aggro_tries = {},   -- индекс брюлинга -> сколько приказов переагра подряд не увели башню
    ---@type table<integer, number>
    interrupt_pending = {},  -- индекс врага -> до какого времени по нему уже летит сбивающий каст
    focus_next = 0.0,        -- следующий пересчёт «самого слабого врага»
    reserve_next = 0.0,      -- следующая проверка «беречь ли камень»
    reserve_flag = false,
    react_next = 0.0,        -- следующая проверка авто-реакций брюлингов
    threat_next = 0.0,       -- следующий опрос «кто меня атакует / кастует в меня»
    bloodthorn_next = 0.0,   -- следующий опрос модификаторов героя на эффект Bloodthorn
    spell_until = 0.0,       -- до этого времени считаем, что по герою применили способность
    attacked_until = 0.0,    -- ... что героя атакуют
    pierce_until = 0.0,      -- до этого времени действует pierce_chance
    pierce_chance = 0.0,     -- наибольший шанс пробить уклонение среди недавно атаковавших, %
    bloodthorn_until = 0.0,  -- до этого времени на герое висит эффект Bloodthorn
    attacking_until = 0.0,   -- ... что герой атакует сам
    ---@type Enum.DrunkenBrawlerState?
    stance_want = nil,
    stance_tries = 0,
    stance_next = 0.0,
    stance_retry = 0.0,
    -- версия 1.4
    escape_on = false,       -- режим побега включён клавишей-переключателем
    ---@type table<string, boolean>
    key_prev = {},           -- имя бинда в ui -> была ли клавиша зажата на прошлом тике (свой фронт нажатия)
    ---@type table<string, number>
    manual = {},             -- вид ручного каста брюлинга -> до какого времени ждём возможности его отдать
    team_next = 0.0,         -- следующая проверка командных предметов
    ks_next = 0.0,           -- следующая проверка килл-стила
    tp_next = 0.0,           -- следующий опрос «герой читает свиток телепорта»
    tp_flag = false,
    ---@type table<string, boolean>
    broken = {},             -- модули, отключённые после ошибки (см. guarded)
    -- версия 1.8: источник приказа
    ---@type string?
    own_reason = nil,        -- какой модуль скрипта отдал последний приказ
    own_time = 0.0,
    ---@type integer?
    other_order = nil,       -- последний приказ не от скрипта: тип (Enum.UnitOrder), подпись, способность
    other_id = "",
    other_ability = "",
    other_time = 0.0,
    other_line = "",         -- последняя строка о чужом приказе в журнале и когда она записана
    other_logged = 0.0,
    -- версия 1.9: порядок комбо
    ---@type string[]
    order = STEPS.order,     -- шаги комбо в порядке списка «Combo order»
    order_line = "",         -- тот же порядок строкой: по ней видно, что его поменяли
    order_next = 0.0,        -- следующее чтение порядка из меню
    order_notice = 0.0,      -- до этого времени новый порядок показывается на экране
    -- версия 1.10: Hit & Run
    hr_start = 0.0,          -- когда начался последний замах героя (0 — неизвестно)
    hr_point = 0.0,          -- через сколько секунд после начала замаха наносится удар
    ---@type integer?
    hr_act = nil,            -- активность героя на прошлом тике (NPC.GetActivity)
    hr_moved = false,        -- после удара отдан приказ движения: атаку нужно приказать заново
    hr_move_time = 0.0,
    ---@type Vector?
    hr_move_pos = nil,       -- куда был последний шаг
    ---@type table<number, boolean>
    hr_seen = {},            -- активности анимаций героя, уже записанные в журнал
    hr_line = "",            -- последняя строка о замахе в журнале и когда она записана
    hr_logged = 0.0,
    -- версия 1.11: быстрые стойки
    ---@type table<integer, integer>
    stance_after = {},       -- стойка -> стойка после одного нажатия Drunken Brawler (узнаётся по ходу матча)
    ---@type integer?
    stance_from = nil,       -- из какой стойки отдано одиночное нажатие: ждём, во что она превратится
    ---@type integer?
    stance_burst = nil,      -- отдано двойное нажатие; значение — стойка после первого из двух
    stance_burst_fail = 0,   -- сколько раз из двух нажатий сработало одно (2 — двойное нажатие отключено)
    ---@type integer?
    stance_owed = nil,       -- второе нажатие перенесено на следующий тик; значение — нужная стойка
    stance_notice = 0.0,     -- до этого времени на экране «Авто-стойка: ВКЛ/ВЫКЛ»
    -- версия 1.11: призванные, сплит ради TP
    summons_next = 0.0,      -- следующий поиск вражеских призванных существ
    tps_next = 0.0,          -- следующая проверка «враг телепортируется»
    tps_logged = 0.0,        -- когда в журнал последний раз писалось «не успеваем»
    fast_scan_until = 0.0,   -- после своего Primal Split брюлингов ищем 10 раз в секунду
    ---@type table<integer, number>
    attacked_recent = {},    -- индекс вражеского героя -> когда по нему последний раз отдан приказ атаки
    ---@type table<integer, number>
    linkens_pop = {},        -- версия 1.12: индекс врага -> когда Cyclone, брошенный в его Linken's Sphere, будет поглощён
    -- версия 1.13
    ---@type {pos: Vector, time: number}[]
    coil_centers = {},       -- центры Dream Coil, записанные при появлении катушки
    coil_logged = 0.0,       -- когда в журнал последний раз писалось «не тяну»
    split_cast_until = 0.0,  -- до этого времени идёт замах Primal Split и превращение: стойку не трогаем
    ---@type table<integer, {attack_at: number, give_up: number, ordered: number?, moved: boolean?}>
    wind_walk = {},          -- версия 1.14: индекс Storm -> удар из Wind Walk (когда атаковать, когда бросить ждать)
    -- версия 1.15: проверка Fire Pull и сейв союзника
    ---@type table?
    pull_watch = nil,        -- последний свой Fire Pull: ждём каста и смотрим, куда уехала цель
    ---@type table<integer, boolean>
    ---@type integer?
    pull_good = nil,         -- формат, после которого цель уехала куда задано
    ---@type integer?
    pull_format = nil,       -- формат, выбранный автоподбором, если меню запись не приняло
    pull_setting = false,    -- автоподбор сейчас сам пишет формат в меню
    ---@type table<integer, number>
    saved = {},              -- индекс союзника -> до какого времени его не спасаем повторно
    save_next = 0.0,         -- следующая проверка «кого спасать»
    -- версия 1.16
    ---@type {pos: Vector, radius: number, lands: number, name: string}[]
    strikes = {},            -- отложенные удары врага по области: где, какой радиус, когда сработает
    ---@type table<integer, {name: string, time: number}>
    cast_seen = {},          -- индекс врага -> долгий замах, который у него идёт, и когда он замечен
    -- версия 1.18
    ---@type string?
    act = nil,               -- что именно приказано (юнит, способность, цель): попадает в строку журнала о приказе
    ---@type table<integer, string>
    wait_why = {},           -- индекс брюлинга -> почему он пока не применяет способность по цели комбо (для журнала)
    ---@type number?
    pull_wait = nil,         -- с какого времени Fire Pull ждёт, пока спам-фильтр чита пропустит два приказа за тик
    pull_hold = 0.0,         -- до этого времени рывок по цели комбо не приказываем: приказы не становились кастом
    stance_manual_until = 0.0,   -- до этого времени авто-стойку не трогаем: игрок сам нажал Drunken Brawler
    -- версия 1.19
    ---@type {pos: Vector, time: number, caster: CNPC}?
    chrono = nil,            -- последний вражеский Chronosphere: центр купола, когда появился и кто поставил
    chrono_next = 0.0,       -- следующая проверка «союзник в куполе»
    storm_busy_until = 0.0,  -- до этого времени Storm идёт поднимать Void: комбо его не трогает
}

local function reset_state()
    state.hero, state.last_local, state.is_brewmaster, state.target = nil, nil, false, nil
    state.next_order, state.busy_until = 0.0, 0.0
    state.attack_index, state.attack_time = -1, 0.0
    state.clap_step_deadline, state.em_next, state.em_dodge_until = 0.0, 0.0, 0.0
    state.inventory, state.blink, state.inventory_next = {}, nil, 0.0
    state.brewlings, state.next_scan = {}, 0.0
    state.split_active, state.split_end = false, 0.0
    state.unit_next, state.unit_attack = {}, {}
    state.unit_micro, state.unit_kite, state.interrupt_pending = {}, {}, {}
    state.unit_aggro, state.unit_aggro_tries = {}, {}
    state.focus_next, state.reserve_next, state.reserve_flag = 0.0, 0.0, false
    state.react_next, state.threat_next, state.bloodthorn_next = 0.0, 0.0, 0.0
    state.spell_until, state.attacked_until, state.attacking_until = 0.0, 0.0, 0.0
    state.pierce_until, state.pierce_chance, state.bloodthorn_until = 0.0, 0.0, 0.0
    state.stance_want, state.stance_tries = nil, 0
    state.stance_next, state.stance_retry = 0.0, 0.0
    state.escape_on, state.key_prev, state.manual = false, {}, {}
    state.team_next, state.ks_next, state.tp_next, state.tp_flag = 0.0, 0.0, 0.0, false
    state.broken = {}
    state.own_reason, state.own_time = nil, 0.0
    state.other_order, state.other_id, state.other_ability, state.other_time = nil, "", "", 0.0
    state.other_line, state.other_logged = "", 0.0
    state.order, state.order_line, state.order_next, state.order_notice = STEPS.order, "", 0.0, 0.0
    state.hr_start, state.hr_point, state.hr_act, state.hr_moved = 0.0, 0.0, nil, false
    state.hr_move_time, state.hr_move_pos, state.hr_seen = 0.0, nil, {}
    state.hr_line, state.hr_logged = "", 0.0
    state.stance_after, state.stance_from, state.stance_burst, state.stance_burst_fail = {}, nil, nil, 0
    state.stance_owed, state.stance_notice = nil, 0.0
    state.summons_next, state.tps_next, state.tps_logged, state.fast_scan_until = 0.0, 0.0, 0.0, 0.0
    state.attacked_recent, state.linkens_pop = {}, {}
    state.coil_centers, state.coil_logged, state.split_cast_until = {}, 0.0, 0.0
    state.wind_walk = {}
    state.pull_watch, state.pull_good, state.pull_format, state.pull_setting = nil, nil, nil, false
    state.saved, state.save_next = {}, 0.0
    state.strikes, state.cast_seen = {}, {}
    state.act, state.wait_why, state.pull_wait = nil, {}, nil
    state.pull_hold, state.stance_manual_until = 0.0, 0.0
    state.chrono, state.chrono_next, state.storm_busy_until = nil, 0.0, 0.0
end

--#endregion

--#region Вспомогательные функции ---------------------------------------------------------------

---Дальность применения: Ability.GetCastRange, а если он вернул 0 — значение из данных игры.
---@param ability CAbility
---@param fallback number
---@return number
local function cast_range(ability, fallback)
    local r = Ability.GetCastRange(ability)
    if r and r > 0 then return r end
    return fallback
end

---Способность юнита, если она выучена, не скрыта и её можно применить прямо сейчас.
---@param npc CNPC
---@param name string
---@return CAbility?
local function ready_ability(npc, name)
    local ability = NPC.GetAbility(npc, name)
    if ability and Ability.GetLevel(ability) > 0 and not Ability.IsHidden(ability)
        and Ability.IsCastable(ability, NPC.GetMana(npc)) then
        return ability
    end
    return nil
end

---Предмет из кэша ещё существует и готов к применению (IsCastable проверяет ману, кулдаун и слот).
---@param item CItem
---@param mana number
---@return boolean
local function item_ready(item, mana)
    return Abilities.Contains(item) and Ability.IsCastable(item, mana)
end

---@param npc CNPC
---@return boolean
local function is_spell_immune(npc)
    return NPC.HasState(npc, MS.MODIFIER_STATE_MAGIC_IMMUNE)
        or NPC.HasState(npc, MS.MODIFIER_STATE_DEBUFF_IMMUNE)
        or NPC.HasState(npc, MS.MODIFIER_STATE_INVULNERABLE)
end

---@param npc CNPC
---@return boolean
local function is_disabled(npc)
    return NPC.IsStunned(npc) or NPC.HasState(npc, MS.MODIFIER_STATE_HEXED)
end

---Юнит может выполнять приказы (жив, не в стане и не в хексе).
---@param npc CNPC
---@return boolean
local function can_act(npc)
    return Entity.IsAlive(npc) and not is_disabled(npc)
end

---Юнит ещё существует и жив. Между сканированиями брюлинг может исчезнуть — обращаться к нему нельзя.
---@param npc CNPC
---@return boolean
local function npc_valid(npc)
    return NPCs.Contains(npc) and Entity.IsAlive(npc)
end

---@param ability CAbility
---@return boolean
local function pierces_immunity(ability)
    return Ability.GetImmunityType(ability, false) == Enum.ImmunityTypes.SPELL_IMMUNITY_ENEMIES_YES
end

---@param t number
---@return boolean
local function can_order(t)
    return t >= state.next_order and Humanizer.IsSafeToCastOrder()
end

-- Какой модуль сейчас отдаёт приказы: выставляется в OnUpdate перед каждым модулем и попадает в журнал.
local reason = "?"

---Пишет строку в консоль чита (Log.Write), если включён журнал приказов. Сбой журнала не должен мешать игре.
---@param text string
local function log_line(text)
    -- Log.Write пишет в консоль чита и в его debug.log (проверено в игре 2026-12-08)
    if ui.debug:Get() then pcall(Log.Write, "[BREW] " .. text) end
end

---Отмечает отданный приказ: пауза до следующего и строка в журнале с причиной.
---@param t number
---@param extra? number
local function order_done(t, extra)
    state.next_order = t + ui.order_delay:Get() / 1000 + (extra or 0)
    state.own_reason, state.own_time = reason, t        -- для строки «источник приказа» на экране
    -- версия 1.18: после причины и времени — что именно приказано (кто, что, по кому), если это известно
    local what = state.act
    state.act = nil
    log_line(what and string.format("%s, %.1f, %s", reason, t, what) or string.format("%s, %.1f", reason, t))
end

---Вызывает модуль версии 1.4 так, чтобы его ошибка не ломала остальной скрипт. Первая ошибка пробрасывается
---дальше — чит запишет её в debug.log, — а сам модуль отключается до конца матча (state.broken).
---@param name string
---@param fn function
---@param ... any
---@return any
local function guarded(name, fn, ...)
    if state.broken[name] then return false end
    local ok, result = pcall(fn, ...)
    if ok then return result end
    state.broken[name] = true
    error("[brewmaster] module '" .. name .. "' is disabled after an error: " .. tostring(result), 0)
end

---Клавиша бинда зажата. Бинд без клавиши (KEY_NONE или BUTTON_CODE_INVALID) считаем не зажатым сами: что вернёт
---IsDown у неназначенного бинда, дока не говорит, а чит хранит такой бинд как [0, -1].
---@param bind CMenuBind
---@return boolean
local function bind_down(bind)
    local key = bind:Get(0)
    if key == Enum.ButtonCode.KEY_NONE or key == Enum.ButtonCode.BUTTON_CODE_INVALID then return false end
    return bind:IsDown() and not Input.IsInputCaptured()
end

---Клавиша бинда нажата именно на этом тике (фронт считаем сами по IsDown: тик OnUpdate и кадр не совпадают).
---@param name string  имя бинда в таблице ui
---@return boolean
local function key_pressed(name)
    local down = bind_down(ui[name])
    local was = state.key_prev[name]
    state.key_prev[name] = down
    return down and not was
end

-- Переключатели способностей (версия 1.7). У каждой способности, которую скрипт нажимает сам, один переключатель:
-- он хранится в меню, читается логикой через allowed() и рисуется меткой на панели способностей (см. оверлей).

---@class AbilityToggle
---@field unit "hero"|"earth"|"storm"|"fire"|"void"  у кого эта способность
---@field ability string                        внутреннее имя способности (npc_abilities.json)
---@field short string                          подпись, если иконка не загрузилась
---@field en string                             что включает переключатель — строка подсказки
---@field ru string
---@field get fun(): boolean                    состояние в меню
---@field set fun(on: boolean)                  записать состояние в меню

---@type AbilityToggle[]
local TOGGLES = {}
---@type table<string, AbilityToggle>
local TOGGLE_BY_ABILITY = {}

do
    ---@param unit "hero"|"earth"|"storm"|"fire"|"void"
    ---@param ability string
    ---@param short string
    ---@param en string
    ---@param ru string
    ---@param get fun(): boolean
    ---@param set fun(on: boolean)
    local function add_toggle(unit, ability, short, en, ru, get, set)
        local toggle = { unit = unit, ability = ability, short = short, en = en, ru = ru, get = get, set = set }
        TOGGLES[#TOGGLES + 1] = toggle
        TOGGLE_BY_ABILITY[ability] = toggle
    end

    ---Переключатель — элемент списка с картинками (у MultiSelect и запасного MultiCombo одинаковые Get и Set).
    ---@param list CMenuMultiSelect|CMenuMultiComboBox
    ---@param id string
    ---@return fun(): boolean
    ---@return fun(on: boolean)
    local function list_item(list, id)
        return function() return list:Get(id) end, function(on) list:Set(id, on) end
    end

    add_toggle("hero", AB.clap, "TC", "Thunder Clap in the combo", "Thunder Clap в комбо", list_item(ui.combo_order, "Thunder Clap"))
    add_toggle("hero", AB.cinder, "CB", "Cinder Brew in the combo", "Cinder Brew в комбо", list_item(ui.combo_order, "Cinder Brew"))
    add_toggle("hero", AB.brawler, "DB", "Auto stance switching", "Автопереключение стоек",
        function() return ui.st_enabled:Get() end, function(on) ui.st_enabled:Set(on) end)
    add_toggle("hero", AB.split, "PS", "Primal Split in the combo", "Primal Split в комбо", list_item(ui.combo_order, "Primal Split"))
    add_toggle("earth", AB.boulder, "HB", "Earth throws Hurl Boulder by itself", "Earth сам бросает Hurl Boulder",
        list_item(ui.sp_abilities, "Hurl Boulder"))
    add_toggle("storm", AB.dispel, "DM", "Storm casts Dispel Magic by itself", "Storm сам применяет Dispel Magic",
        list_item(ui.sp_abilities, "Dispel Magic"))
    add_toggle("storm", AB.cyclone, "CY", "Storm casts Cyclone by itself", "Storm сам применяет Cyclone",
        list_item(ui.sp_abilities, "Cyclone"))
    add_toggle("storm", AB.wind_walk, "WW", "Storm uses Wind Walk by itself", "Storm сам уходит в Wind Walk",
        list_item(ui.sp_abilities, "Wind Walk"))
    -- версия 1.17: Fire Pull — такой же элемент списка, как остальные (раньше его включал список направления)
    add_toggle("fire", AB.pull, "FP", "Fire uses Fire Pull by itself", "Fire сам применяет Fire Pull",
        list_item(ui.sp_abilities, "Fire Pull"))
end

-- Если меню не приняло запись (Set), метка живёт своим состоянием, пока значение в меню не поменяют руками.
---@type table<string, {on: boolean, menu: boolean}>
local forced = {}

---Включена ли способность: её переключатель в меню (или состояние с панели, если меню запись не приняло).
---У способности без переключателя — всегда true.
---@param ability string
---@return boolean
local function allowed(ability)
    local toggle = TOGGLE_BY_ABILITY[ability]
    if not toggle then return true end
    local menu = toggle.get()
    local override = forced[ability]
    if override then
        if override.menu == menu then return override.on end
        forced[ability] = nil                    -- значение в меню изменили руками — оно снова главное
    end
    return menu
end

---Переключает способность (клик по метке). Запись в меню — в pcall: если чит её не принял, состояние остаётся
---за скриптом и в журнал уходит пометка.
---@param toggle AbilityToggle
---@param source string  откуда пришёл клик: "event" (OnKeyEvent) или "poll" (опрос мыши)
local function flip(toggle, source)
    local on = not allowed(toggle.ability)
    pcall(toggle.set, on)
    pcall(apply_dependencies)      -- версия 1.15: вкладка гаснет и от метки или клавиши (вызовет ли чит колбэк на Set, неизвестно)
    local menu = toggle.get()
    forced[toggle.ability] = menu ~= on and { on = on, menu = menu } or nil
    log_line(string.format("toggle %s -> %s (%s%s)", toggle.ability, on and "on" or "off", source,
        menu ~= on and ", menu did not accept Set" or ""))
end

---Способность, которую скрипту разрешено применять самому (переключатель включён) и которая сейчас готова.
---@param npc CNPC
---@param name string
---@return CAbility?
local function auto_ability(npc, name)
    if not allowed(name) then return nil end
    return ready_ability(npc, name)
end

---@param hero CHero?
---@return boolean
local function is_valid_target(hero)
    return hero ~= nil and Heroes.Contains(hero) and Entity.IsAlive(hero) and not Entity.IsDormant(hero)
end

---@param name string
---@return boolean
local function is_brewling_name(name)
    return name:sub(1, #BREWLING_PREFIX) == BREWLING_PREFIX
end

---@param name string
---@return "earth"|"storm"|"fire"|"void"|"unknown"
local function brewling_kind(name)
    if name:find("_earth_", 1, true) then return "earth" end
    if name:find("_storm_", 1, true) then return "storm" end
    if name:find("_fire_", 1, true) then return "fire" end
    if name:find("_void_", 1, true) then return "void" end
    return "unknown"
end

--#endregion

--#region Брюлинги и цель -----------------------------------------------------------------------

---Ищет живых брюлингов игрока и обновляет состояние Primal Split.
---Полный перебор NPC дорогой, поэтому идёт раз в секунду, а появление и исчезновение брюлингов
---ловят колбэки OnNpcSpawned / OnEntityDestroy — они сбрасывают next_scan и вызывают перебор сразу.
---@param hero CHero
---@param t number
local function scan_brewlings(hero, t)
    if t < state.next_scan then return end
    state.next_scan = t + (t < state.fast_scan_until and 0.1 or 1.0)     -- после своего Primal Split — чаще

    local player_id = Hero.GetPlayerID(hero)
    ---@type Brewling[]
    local list = {}
    for _, npc in pairs(NPCs.GetAll()) do
        if Entity.IsAlive(npc) and Entity.IsSameTeam(npc, hero) then
            local name = NPC.GetUnitName(npc)
            if is_brewling_name(name) and NPC.IsControllableByPlayer(npc, player_id) then
                list[#list + 1] = { npc = npc, kind = brewling_kind(name), index = Entity.GetIndex(npc) }
            end
        end
    end
    table.sort(list, function(a, b) return a.kind < b.kind end)   -- earth первым: он же «якорь» для поиска цели
    state.brewlings = list

    -- [допущение] ≥ 2 брюлингов = Primal Split; один — компаньон (brewmaster_primal_companion, Aghanim's)
    local active = #list >= 2
    if active and not state.split_active then
        local ult = NPC.GetAbility(hero, AB.split)
        local level = ult and Ability.GetLevel(ult) or 0
        state.split_end = t + (SPLIT_DURATION[level] or SPLIT_DURATION[#SPLIT_DURATION])
        state.unit_next, state.unit_attack = {}, {}
        state.unit_micro, state.unit_kite, state.interrupt_pending = {}, {}, {}
        state.unit_aggro, state.unit_aggro_tries = {}, {}
        state.wind_walk = {}
        state.focus_next = 0.0
        state.wait_why, state.pull_hold = {}, 0.0
    end
    state.split_active = active

    -- Уточняем таймер по модификатору брюлинга, в имени которого есть "primal_split" (имя не из доки — только поиск)
    if active then
        for _, modifier in pairs(NPC.GetModifiers(list[1].npc)) do
            if Modifier.GetName(modifier):find("primal_split", 1, true) then
                local die_time = Modifier.GetDieTime(modifier)
                if die_time > t then state.split_end = die_time end
            end
        end
    end
end

---Каждый тик выбрасывает из списка исчезнувших и мёртвых брюлингов (дёшево: в списке 1–4 юнита).
local function prune_brewlings()
    local list = state.brewlings
    for i = #list, 1, -1 do
        if not npc_valid(list[i].npc) then table.remove(list, i) end
    end
    if #list < 2 then state.split_active = false end
end

---Точка, от которой ищем цель: герой, а во время Primal Split — первый брюлинг.
---@param hero CHero
---@return Vector
local function anchor_position(hero)
    local first = state.brewlings[1]
    if state.split_active and first then
        return Entity.GetAbsOrigin(first.npc)
    end
    return Entity.GetAbsOrigin(hero)
end

---@param hero CHero
---@param anchor Vector
---@return CHero?
local function find_target(hero, anchor)
    local team = Entity.GetTeamNum(hero)
    if ui.target_mode:Get() == 0 then
        -- Input.GetNearestHeroToCursor уже исключает невидимых, иллюзии и мёртвых (хинт в input.md)
        local nearest = Input.GetNearestHeroToCursor(team, ENEMY)
        if nearest and Entity.GetAbsOrigin(nearest):Distance2D(Input.GetWorldCursorPos()) <= ui.cursor_radius:Get() then
            return nearest
        end
        return nil
    end
    local best, best_dist = nil, math.huge
    for _, enemy in pairs(Heroes.InRadius(anchor, ui.hero_radius:Get(), team, ENEMY, true, true)) do
        if Entity.IsAlive(enemy) then
            local dist = Entity.GetAbsOrigin(enemy):Distance2D(anchor)
            if dist < best_dist then best, best_dist = enemy, dist end
        end
    end
    return best
end

---Вражеский герой с наименьшим здоровьем в радиусе, которого можно атаковать.
---@param hero CHero
---@param anchor Vector
---@param radius number
---@return CHero?
local function find_weakest(hero, anchor, radius)
    local best, best_hp = nil, math.huge
    for _, enemy in pairs(Heroes.InRadius(anchor, radius, Entity.GetTeamNum(hero), ENEMY, true, true)) do
        if Entity.IsAlive(enemy) and not NPC.HasState(enemy, MS.MODIFIER_STATE_INVULNERABLE)
            and not NPC.HasState(enemy, MS.MODIFIER_STATE_ATTACK_IMMUNE) then
            local hp = Entity.GetHealth(enemy)
            if hp < best_hp then best, best_hp = enemy, hp end
        end
    end
    return best
end

---Держит цель, пока она валидна и не убежала слишком далеко; иначе ищет новую.
---Во время Primal Split в режиме «Самый слабый враг» цель пересчитывается дважды в секунду.
---@param hero CHero
---@param anchor Vector
---@param wanted boolean
---@param t number
local function update_target(hero, anchor, wanted, t)
    if not wanted then
        state.target = nil
        return
    end
    if state.split_active and ui.mc_focus:Get() == 1 then
        if t >= state.focus_next or not is_valid_target(state.target) then
            state.focus_next = t + 0.5
            state.target = find_weakest(hero, anchor, 1200) or find_target(hero, anchor)
        end
        return
    end
    local target = state.target
    if target and is_valid_target(target) and Entity.GetAbsOrigin(target):Distance2D(anchor) <= 3000 then
        return
    end
    state.target = find_target(hero, anchor)
end

--#endregion

--#region Комбо героя ---------------------------------------------------------------------------

---Кэш инвентаря: какие предметы из ITEMS есть у героя и включены в меню, и какой у него Blink.
---Обновляется раз в секунду и сразу после OnUnitInventoryUpdated или смены списка в меню —
---вместо ~45 запросов NPC.GetItem на каждый тик комбо.
---@param hero CHero
---@param t number
local function refresh_inventory(hero, t)
    if t < state.inventory_next then return end
    state.inventory_next = t + 1.0

    ---@type OwnedItem[]
    local list = {}
    for _, def in ipairs(ITEMS) do
        -- версия 1.19: через allowed() — у предмета тот же переключатель, что и метка на его слоте в HUD
        if allowed("item:" .. def.label) then
            for _, name in ipairs(def.names) do
                local item = NPC.GetItem(hero, name, true)   -- isReal = true: слоты 1-6 и нейтральный
                if item then
                    list[#list + 1] = { def = def, item = item }
                    break
                end
            end
        end
    end
    state.inventory = list

    state.blink = nil
    for _, name in ipairs(BLINKS) do
        local item = NPC.GetItem(hero, name, true)
        if item then
            state.blink = item
            break
        end
    end
end

-- формат приказа Fire Pull поменяли руками — автоподбор начинает заново (свою запись в меню он помечает сам)
ui.sp_pull_format:SetCallback(function()
    if state.pull_setting then return end
    state.pull_format, state.pull_good = nil, nil
end, false)
ui.items:SetCallback(function() state.inventory_next = 0.0 end, false)
ui.neutral:SetCallback(function() state.inventory_next = 0.0 end, false)

---Пытается применить один предмет заданной фазы из кэша инвентаря. true — приказ отдан.
---@param hero CHero
---@param target CHero
---@param dist number
---@param phase 1|2
---@param spells_left boolean  ещё есть доступные Cinder Brew / Thunder Clap
---@param mana number
---@param t number
---@return boolean
local function use_items(hero, target, dist, phase, spells_left, mana, t)
    local immune = is_spell_immune(target)
    local disabled = is_disabled(target)
    -- для направленных предметов считаем дистанцию между краями моделей: герой, стоящий вплотную,
    -- находится от центра цели дальше 150 (дальность Abyssal Blade); если чуть не хватит — герой сам подойдёт
    local edge_dist = dist - NPC.GetHullRadius(hero) - NPC.GetHullRadius(target)

    -- Linken's Sphere: 0 — кидать всё равно, 1 — не кидать направленное, 2 — сначала сбить предметом из списка.
    -- Пока защита висит и сбить нечем, направленные предметы не тратятся (как в режиме 1).
    local linkens_mode = ui.linkens_mode:Get()
    local linkens = linkens_mode ~= 0 and NPC.IsLinkensProtected(target)
    if linkens and linkens_mode == 2 then
        for _, owned in ipairs(state.inventory) do
            local def, item = owned.def, owned.item
            if def.kind == "target" and ui.linkens_breakers:Get(def.label) and item_ready(item, mana)
                and edge_dist <= cast_range(item, def.range)
                and not (def.charges and Item.GetCurrentCharges(item) <= 0)
                and not (immune and not pierces_immunity(item)) then
                Ability.CastTarget(item, target, false, false, false, ORDER_ID)
                order_done(t)
                return true
            end
        end
    end

    local hp_pct = Entity.GetHealth(hero) / math.max(Entity.GetMaxHealth(hero), 1) * 100
    for _, owned in ipairs(state.inventory) do
        local def, item = owned.def, owned.item
        if def.phase == phase and item_ready(item, mana) then
            local on_enemy = def.kind == "target" or def.kind == "point"   -- эффект ложится на врага
            local ok
            if def.kind == "notarget" or def.kind == "self" then
                ok = dist <= def.range
            elseif def.kind == "target" then
                ok = edge_dist <= cast_range(item, def.range)
            else
                ok = dist <= cast_range(item, def.range)
            end
            if def.min_range and dist < def.min_range then ok = false end
            if def.disable and disabled then ok = false end
            if def.after_spells and spells_left then ok = false end
            if def.charges and Item.GetCurrentCharges(item) <= 0 then ok = false end
            if on_enemy and immune and not pierces_immunity(item) then ok = false end
            if def.kind == "target" and linkens then ok = false end
            -- условия версии 1.4
            if def.hp_below and hp_pct > ui[def.hp_below]:Get() then ok = false end
            if def.hp_above and hp_pct < ui[def.hp_above]:Get() then ok = false end
            if def.needs_spells and not spells_left then ok = false end
            if def.stun_opt and disabled and not ui.cond_stun:Get(def.label) then ok = false end
            if def.no_root and NPC.HasState(hero, MS.MODIFIER_STATE_ROOTED) then ok = false end
            if ok then
                if def.kind == "target" then
                    Ability.CastTarget(item, target, false, false, false, ORDER_ID)
                elseif def.kind == "self" then
                    Ability.CastTarget(item, hero, false, false, false, ORDER_ID)
                elseif def.kind == "point" then
                    Ability.CastPosition(item, Entity.GetAbsOrigin(target), false, false, false, ORDER_ID, true)
                else
                    Ability.CastNoTarget(item, false, false, false, ORDER_ID)
                end
                if def.channel then
                    state.busy_until = t + def.channel + 0.3      -- канал: не перебивать следующими приказами
                end
                order_done(t)
                return true
            end
        end
    end
    return false
end

---Позиции вражеских героев рядом с точкой, по которым попадёт Thunder Clap (живые, без иммунитета к магии).
---@param hero CHero
---@param pos Vector
---@param radius number
---@return Vector[]
local function clap_victims(hero, pos, radius)
    local out = {}
    for _, enemy in pairs(Heroes.InRadius(pos, radius, Entity.GetTeamNum(hero), ENEMY, true, true)) do
        if Entity.IsAlive(enemy) and not is_spell_immune(enemy) then
            out[#out + 1] = Entity.GetAbsOrigin(enemy)
        end
    end
    return out
end

---@param positions Vector[]
---@param center Vector
---@param radius number
---@return integer
local function count_within(positions, center, radius)
    local n = 0
    for _, p in ipairs(positions) do
        if p:Distance2D(center) <= radius then n = n + 1 end
    end
    return n
end

---Thunder Clap с учётом числа целей. true — отдан приказ (подшаг к группе или сам Clap).
---@param hero CHero
---@param clap CAbility
---@param my_pos Vector
---@param need integer        сколько вражеских героев должно попасть в радиус
---@param t number
---@param must_hit? Vector    позиция цели комбо: она обязана попасть в радиус
---@param allow_step boolean  можно ли подшагнуть к центру группы
---@return boolean
local function try_clap(hero, clap, my_pos, need, t, must_hit, allow_step)
    local radius = ui.clap_radius:Get() - 40
    local near = clap_victims(hero, my_pos, radius + 400)
    if #near == 0 then return false end
    need = math.min(need, #near)                 -- не ждём больше героев, чем есть рядом
    local here = count_within(near, my_pos, radius)

    -- подшаг к центру группы, если оттуда Clap заденет больше героев; ждём не дольше 0.7 с
    if allow_step and here < #near then
        local sum_x, sum_y = 0, 0
        for _, p in ipairs(near) do sum_x, sum_y = sum_x + p.x, sum_y + p.y end
        local center = Vector(sum_x / #near, sum_y / #near, my_pos.z)
        local step = my_pos:Distance2D(center)
        if step > 60 and step <= 400 and count_within(near, center, radius) > here
            and (not must_hit or must_hit:Distance2D(center) <= radius) then
            if state.clap_step_deadline == 0 then state.clap_step_deadline = t + 0.7 end
            if t < state.clap_step_deadline then
                NPC.MoveTo(hero, center, false, false, false, false, ORDER_ID, true)
                order_done(t)
                return true
            end
        end
    end

    if here >= need and (not must_hit or must_hit:Distance2D(my_pos) <= radius) then
        Ability.CastNoTarget(clap, false, false, false, ORDER_ID)
        state.busy_until = t + Ability.GetCastPoint(clap, true) + 0.1
        state.clap_step_deadline = 0.0
        order_done(t)
        return true
    end
    return false
end

---Читает порядок шагов из списка «Combo order» (версия 1.9). Неизвестные и повторные идентификаторы пропускаются,
---а шаги, которых в ответе списка нет, дописываются в конец в порядке по умолчанию: что бы ни вернул чит,
---порядок получается полным.
---@return string[]
local function read_order()
    ---@type any
    local list = ui.combo_order
    local ok, ids = pcall(function() return list:List() end)
    ---@type string[]
    local order = {}
    ---@type table<string, boolean>
    local seen = {}
    if ok and type(ids) == "table" then
        for _, id in ipairs(ids) do
            if type(id) == "string" and STEPS.known[id] and not seen[id] then
                seen[id] = true
                order[#order + 1] = id
            end
        end
    end
    for _, id in ipairs(STEPS.order) do
        if not seen[id] then order[#order + 1] = id end
    end
    return order
end

---Обновляет state.order четыре раза в секунду. Смена порядка пишется в журнал и 4 секунды видна на экране
---(первое чтение после загрузки — только в журнал).
---@param t number
local function refresh_order(t)
    if t < state.order_next then return end
    state.order_next = t + 0.25
    local order = read_order()
    local line = table.concat(order, " > ")
    if line ~= state.order_line then
        if state.order_line ~= "" then state.order_notice = t + 4.0 end
        state.order, state.order_line = order, line
        log_line("combo order: " .. line)
    end
end

---Условия Primal Split в комбо (версия 1.9): дистанция до цели, HP цели, своё HP, число вражеских героев рядом.
---@param hero CHero
---@param target CHero
---@param my_pos Vector
---@param dist number
---@return boolean
local function split_wanted(hero, target, my_pos, dist)
    if dist > ui.split_dist:Get() then return false end
    if Entity.GetHealth(target) / math.max(Entity.GetMaxHealth(target), 1) * 100 > ui.split_target_hp:Get() then return false end
    if Entity.GetHealth(hero) / math.max(Entity.GetMaxHealth(hero), 1) * 100 > ui.split_my_hp:Get() then return false end
    local need = ui.split_enemies:Get()
    if need > 1 then
        local count = 0
        for _, enemy in pairs(Heroes.InRadius(my_pos, 900, Entity.GetTeamNum(hero), ENEMY, true, true)) do
            if Entity.IsAlive(enemy) then count = count + 1 end
        end
        if count < need then return false end
    end
    return true
end

-- ===== Hit & Run (версия 1.10) =====
-- Цикл атаки: замах → удар (через hr_point после начала замаха) → остаток анимации и ожидание следующей атаки
-- (всего NPC.GetSecondsPerAttack). После удара остаток анимации можно прервать шагом, а к моменту готовности атаки
-- снова приказать атаку. Начало замаха сообщает событие анимации (OnUnitAnimation) или, запасным способом, смена
-- активности героя на атаку (HR.poll, каждый тик).
-- rate и point — AttackRate и AttackAnimationPoint у npc_dota_hero_brewmaster в npc_heroes.json.
local HR = { rate = 1.7, point = 0.35 }
do
    local GA = Enum.GameActivity
    -- [допущение] активности замаха: обычная атака, её второй вариант и «attack event». Какой из них игра проигрывает
    -- удары Brewmaster, нет ни в доке, ни в данных игры; первая анимация героя каждого вида пишется в журнал.
    ---@type table<number, boolean>
    local SWING = { [GA.ACT_DOTA_ATTACK] = true, [GA.ACT_DOTA_ATTACK2] = true, [GA.ACT_DOTA_ATTACK_EVENT] = true }
    local REPEAT_MOVE = 0.25      -- повторный приказ движения — не раньше, и только если точка сместилась на 40

    ---Секунд на одну атаку; nil — API не отдал осмысленного числа (тогда шагов нет).
    ---@param hero CHero
    ---@return number?
    local function attack_cycle(hero)
        local cycle = NPC.GetSecondsPerAttack(hero, false)
        if type(cycle) == "number" and cycle > 0.1 and cycle < 6.0 then return cycle end
        return nil
    end

    ---Герой атакует: замах или приказ атаки (версия 1.18). С этого момента авто-стойка держит «я атакую» столько,
    ---сколько задано в меню, но не меньше цикла атаки с запасом: иначе стойка сбрасывалась между ударами (журнал
    ---2026-12-09: «Огонь» включался на замахе и выключался за 0.1 с до следующего).
    ---@param hero CHero
    ---@param t number
    function HR.attacking(hero, t)
        local cycle = attack_cycle(hero) or 0.0
        state.attacking_until = math.max(state.attacking_until, t + math.max(ui.st_attack_hold:Get(), cycle + 0.4))
    end

    ---Игрок сам увёл героя приказом движения (версия 1.18): «я атакую» остаётся не дольше одного цикла атаки —
    ---этого хватает на шаг между ударами, а при отходе стойка «бегу» включается без долгого ожидания.
    ---@param hero CHero
    ---@param t number
    function HR.moving(hero, t)
        state.attacking_until = math.min(state.attacking_until, t + (attack_cycle(hero) or 1.0) + 0.3)
    end

    ---Через сколько секунд после начала замаха наносится удар и откуда взято значение.
    ---@param hero CHero
    ---@param cycle number?
    ---@param castpoint any     поле castpoint события анимации; nil — события не было
    ---@return number point
    ---@return string source
    local function hit_point(hero, cycle, castpoint)
        local base = NPC.GetAttackAnimPoint(hero)
        if type(base) ~= "number" or base <= 0 or base > 2.0 then base = HR.point end
        local scale = cycle and cycle / HR.rate or 1.0     -- 100 / скорость атаки, пока базовое время атаки не менялось
        -- castpoint события принимаем, только если он правдоподобен: от половины расчётного до длины цикла атаки
        if type(castpoint) == "number" and castpoint >= 0.03 and castpoint >= base * scale * 0.5
            and castpoint <= math.max(cycle or 2.0, base) then
            return castpoint, "event"
        end
        -- С запасом: [допущение] GetAttackAnimPoint — базовая точка атаки без поправки на скорость. При скорости
        -- атаки выше 100 настоящий удар раньше неё (шаг немного запоздает), при замедлении — пропорционально позже.
        return base * math.max(scale, 1.0), "data"
    end

    ---Начался новый замах героя.
    ---@param hero CHero
    ---@param t number
    ---@param castpoint any
    ---@param source string     "event" — событие анимации, "poll" — смена активности
    function HR.swing(hero, t, castpoint, source)
        local cycle = attack_cycle(hero)
        local point, from = hit_point(hero, cycle, castpoint)
        state.hr_start, state.hr_point, state.hr_moved = t, point, false
        local line = string.format("hit&run swing: via %s, hit in %.2f (%s), castpoint %s, cycle %s", source, point, from,
            type(castpoint) == "number" and string.format("%.2f", castpoint) or "-", cycle and string.format("%.2f", cycle) or "-")
        if line ~= state.hr_line or t - state.hr_logged > 5.0 then      -- одинаковая строка — не чаще раза в 5 секунд
            state.hr_line, state.hr_logged = line, t
            log_line(string.format("%s, %.1f", line, t))
        end
    end

    ---Событие анимации юнита (из OnUnitAnimation): замах героя.
    ---@param data table
    ---@param hero CHero
    function HR.animation(data, hero)
        if data.unit ~= hero then return end
        local act = data.activity
        if type(act) ~= "number" then return end
        local t = GameRules.GetGameTime()
        if not state.hr_seen[act] then      -- по этим строкам в журнале видно, что именно присылает чит
            state.hr_seen[act] = true
            log_line(string.format("hero animation: activity=%s, castpoint=%s, rate=%s, sequence=%s, %.1f", tostring(act),
                tostring(data.castpoint), tostring(data.playbackRate), tostring(data.sequenceName), t))
        end
        if SWING[act] then HR.swing(hero, t, data.castpoint, "event") end
    end

    ---Опрос активности героя (каждый тик): запасной способ заметить замах, если событие анимации не пришло.
    ---@param hero CHero
    ---@param t number
    function HR.poll(hero, t)
        local act = NPC.GetActivity(hero)
        if act == state.hr_act then return end
        state.hr_act = act
        -- событие анимации о том же замахе приходит раньше опроса; 0.15 с заведомо меньше цикла атаки
        if act and SWING[act] and t - state.hr_start > 0.15 then HR.swing(hero, t, nil, "poll") end
    end

    ---Приказ движения героя. Повтор после того же удара — не раньше REPEAT_MOVE и только если точка сместилась.
    ---@param hero CHero
    ---@param destination Vector
    ---@param t number
    ---@param why string        причина для журнала и строки «источник приказа»
    ---@param hold number       сколько секунд после шага герой ещё считается атакующим (для авто-стойки)
    local function step_to(hero, destination, t, why, hold)
        local last = state.hr_move_pos
        if state.hr_moved and last and (t - state.hr_move_time < REPEAT_MOVE or last:Distance2D(destination) < 40) then return end
        reason = why
        NPC.MoveTo(hero, destination, false, false, false, false, ORDER_ID, true)
        state.hr_moved, state.hr_move_time, state.hr_move_pos = true, t, destination
        -- шаг между ударами — всё ещё бой: авто-стойка не должна решить, что герой «бежит и не бьёт»
        state.attacking_until = math.max(state.attacking_until, t + hold)
        order_done(t)
    end

    ---Куда шагать: к курсору или к цели; nil — шаг короче минимального, не нужен.
    ---@param to_cursor boolean
    ---@param my_pos Vector
    ---@param target_pos Vector
    ---@param dist number
    ---@param reach number      дальность атаки героя между центрами: дальность + радиусы моделей героя и цели
    ---@return Vector?
    local function step_destination(to_cursor, my_pos, target_pos, dist, reach)
        local min_move = math.max(ui.hr_min_move:Get(), 1)
        if to_cursor then
            local cursor = Input.GetWorldCursorPos()
            if my_pos:Distance2D(cursor) >= min_move then return cursor end
            return nil
        end
        -- к врагу: подойти так, чтобы цель оказалась на «запас дальности» глубже края дальности атаки
        local need = dist - math.max(reach - ui.hr_keep:Get(), 0)
        if need >= min_move then return my_pos:Extend2D(target_pos, need) end
        return nil
    end

    ---Атака цели с шагами между ударами (комбо вызывает её перед обычным приказом атаки).
    ---true — модуль сам решил, что делать в этом тике (в том числе «ничего»); false — начало замаха неизвестно,
    ---шаг не нужен или пора бить: действует обычное правило приказа атаки.
    ---@param hero CHero
    ---@param target CHero
    ---@param t number
    ---@param my_pos Vector
    ---@param target_pos Vector
    ---@param dist number
    ---@param same_target boolean   последний приказ атаки был по этой же цели
    ---@return boolean
    function HR.step(hero, target, t, my_pos, target_pos, dist, same_target)
        local reach = NPC.GetAttackRange(hero) + NPC.GetAttackRangeBonus(hero) + NPC.GetHullRadius(hero) + NPC.GetHullRadius(target)
        -- герой обезоружен или цель нельзя атаковать: вместо приказа атаки — движение по настройке
        if NPC.HasState(hero, MS.MODIFIER_STATE_DISARMED) or NPC.HasState(target, MS.MODIFIER_STATE_ATTACK_IMMUNE) then
            local mode = ui.hr_cant:Get()
            if mode ~= 2 then
                local destination = step_destination(mode == 1, my_pos, target_pos, dist, reach)
                if destination then step_to(hero, destination, t, "cant_attack", 0.0) end
            end
            return true
        end
        if not same_target then return false end
        local cycle = attack_cycle(hero)
        local elapsed = t - state.hr_start
        if not cycle or state.hr_start <= 0 or elapsed < 0 then return false end      -- начало замаха неизвестно
        if elapsed < state.hr_point + ui.hr_delay:Get() / 1000 then return true end      -- замах: удар ещё не нанесён
        -- Пора бить снова? Приказ атаки нужен раньше конца цикла на время разворота к цели и возврата в дальность.
        local turn = NPC.GetTimeToFace(hero, target)
        if type(turn) ~= "number" or turn < 0 then turn = 0.0 end
        local speed = NPC.GetMoveSpeed(hero)
        if type(speed) ~= "number" or speed < 100 then speed = 100.0 end
        local lead = math.min(turn, 0.6) + 0.05 + math.max(dist - reach, 0) / speed
        -- пора (или замах был давно): после шага приказ атаки отдаст обычное правило (hr_moved)
        if elapsed >= cycle - lead then return false end
        local destination = step_destination(ui.hr_style:Get() == 1, my_pos, target_pos, dist, reach)
        if destination then step_to(hero, destination, t, "hit_run", cycle) end
        return state.hr_moved
    end
end

---Один шаг комбо героя: максимум один приказ за вызов.
---@param hero CHero
---@param player CPlayer
---@param target CHero
---@param t number
local function hero_combo(hero, player, target, t)
    if not can_act(hero) or t < state.busy_until then return end
    refresh_inventory(hero, t)

    local my_pos = Entity.GetAbsOrigin(hero)
    local target_pos = Entity.GetAbsOrigin(target)
    local dist = my_pos:Distance2D(target_pos)
    local mana = NPC.GetMana(hero)
    local immune = is_spell_immune(target)
    local silenced = NPC.IsSilenced(hero)
    local muted = NPC.HasState(hero, MS.MODIFIER_STATE_MUTED)

    local cinder = not silenced and auto_ability(hero, AB.cinder) or nil
    local clap = not silenced and auto_ability(hero, AB.clap) or nil
    local spells_left = cinder ~= nil or clap ~= nil

    -- 0. В невидимости (Shadow Blade, Silver Edge и т.п.) ничего не применяем — только атака из невидимости
    local stealth = ui.cond_invis:Get() and NPC.HasState(hero, MS.MODIFIER_STATE_INVISIBLE)
    if stealth then
        muted, cinder, clap = true, nil, nil
    end

    -- Шаги в порядке списка «Combo order» (версия 1.9): выполняется первый шаг, которому есть что делать.
    -- wait_split — выше Primal Split стоит способность, которую ещё можно применить.
    local wait_split = false
    for _, id in ipairs(state.order) do
        if id == "Blink" then
            local blink = state.blink
            if blink and not muted and allowed("item:Blink") and dist > ui.blink_min:Get()
                and not NPC.HasState(hero, MS.MODIFIER_STATE_ROOTED) and item_ready(blink, mana) then
                local range = cast_range(blink, RANGE.blink) - 20     -- за пределами дальности блинк короче
                if dist <= range + 400 then
                    local step = math.min(dist - ui.blink_gap:Get(), range)
                    if step > 200 then
                        Ability.CastPosition(blink, my_pos:Extend2D(target_pos, step), false, false, false, ORDER_ID, true)
                        order_done(t, 0.05)
                        return
                    end
                end
            end
        elseif id == "Disables and buffs" then
            -- предметы первой группы: защита, дизейблы, усиление урона (BKB, Abyssal, Veil ...)
            if not muted and ui.combo_order:Get(id) and use_items(hero, target, dist, 1, spells_left, mana, t) then return end
        elseif id == "Other items" then
            if not muted and ui.combo_order:Get(id) and use_items(hero, target, dist, 2, spells_left, mana, t) then return end
        elseif id == "Cinder Brew" then
            -- не пробивает иммунитет к магии: SpellImmunityType = ENEMIES_NO
            if cinder then
                if not immune and dist <= cast_range(cinder, RANGE.cinder) then
                    Ability.CastPosition(cinder, target_pos, false, false, false, ORDER_ID, true)
                    state.busy_until = t + Ability.GetCastPoint(cinder, true) + 0.1
                    order_done(t)
                    return
                end
                wait_split = true
            end
        elseif id == "Thunder Clap" then
            -- цель в радиусе и набралось нужное число героев (при необходимости — подшаг к центру группы)
            if clap then
                if not immune and try_clap(hero, clap, my_pos, ui.clap_min:Get(), t, target_pos, ui.clap_step:Get()) then
                    return
                end
                wait_split = true
            end
        elseif id == "Primal Split" then
            if allowed(AB.split) and not silenced and not stealth and not (wait_split and ui.split_wait:Get())
                and split_wanted(hero, target, my_pos, dist) then
                local ult = ready_ability(hero, AB.split)
                if ult then
                    Ability.CastNoTarget(ult, false, false, false, ORDER_ID)
                    state.busy_until = t + Ability.GetCastPoint(ult, true) + 0.1
                    state.fast_scan_until = t + 3.0
                    order_done(t)
                    return
                end
            end
        end
    end

    -- Атака цели — всегда последней. Приказ отдаём при смене цели; если герой перестал бить — не чаще раза в 0.6 с;
    --    и раз в 2 с на случай, если игрок сам увёл героя другим приказом.
    local target_index = Entity.GetIndex(target)
    -- Версия 1.10: Hit & Run — шаг между ударами. Пока начало замаха неизвестно, действует правило ниже; после шага
    -- (hr_moved) оно же отдаёт приказ атаки заново.
    if ui.hr_enabled:Get()
        and guarded("hit_run", HR.step, hero, target, t, my_pos, target_pos, dist, state.attack_index == target_index) == true then
        return
    end
    local since = t - state.attack_time
    if state.attack_index ~= target_index or state.hr_moved or since > 2.0 or (since > 0.6 and not NPC.IsAttacking(hero)) then
        Player.AttackTarget(player, hero, target, false, false, false, ORDER_ID, true)
        state.attack_index, state.attack_time, state.hr_moved = target_index, t, false
        HR.attacking(hero, t)        -- версия 1.18: стойка атаки — с приказа, а не с замаха
        state.attacked_recent[target_index] = t
        order_done(t)
    end
end

---Thunder Clap вне комбо: по отдельной клавише (с подшагом) или сам, когда в радиусе достаточно героев.
---@param hero CHero
---@param t number
---@return boolean
local function clap_standalone(hero, t)
    local by_key = bind_down(ui.clap_key)
    reason = by_key and "clap_key" or "auto_clap"
    if not by_key then state.clap_step_deadline = 0.0 end
    if not by_key and not ui.clap_auto:Get() then return false end
    if not can_act(hero) or t < state.busy_until or NPC.IsSilenced(hero) then return false end
    local clap = ready_ability(hero, AB.clap)
    if not clap then return false end
    local my_pos = Entity.GetAbsOrigin(hero)
    if by_key then
        return try_clap(hero, clap, my_pos, ui.clap_min:Get(), t, nil, ui.clap_step:Get())
    end
    -- авто: без подшага и не выходя из невидимости
    if NPC.HasState(hero, MS.MODIFIER_STATE_INVISIBLE) then return false end
    local radius = ui.clap_radius:Get() - 40
    if #clap_victims(hero, my_pos, radius) >= ui.clap_auto_min:Get() then
        Ability.CastNoTarget(clap, false, false, false, ORDER_ID)
        state.busy_until = t + Ability.GetCastPoint(clap, true) + 0.1
        order_done(t)
        return true
    end
    return false
end

---Килл-стил (версия 1.4): Thunder Clap без клавиши, если он добивает вражеского героя в радиусе.
---Урон — по уровню из данных игры, умноженный на множитель магического урона цели; таланты не учитываются.
---@param hero CHero
---@param t number
---@return boolean
local function kill_steal(hero, t)
    if not ui.ks_clap:Get() or t < state.ks_next then return false end
    state.ks_next = t + 0.1
    if not can_act(hero) or t < state.busy_until or NPC.IsSilenced(hero) then return false end
    if ui.cond_invis:Get() and NPC.HasState(hero, MS.MODIFIER_STATE_INVISIBLE) then return false end
    local clap = ready_ability(hero, AB.clap)
    if not clap then return false end
    local damage = CLAP_DAMAGE[Ability.GetLevel(clap)] or CLAP_DAMAGE[#CLAP_DAMAGE]
    local margin = ui.ks_margin:Get()
    local radius = ui.clap_radius:Get() - 40
    for _, enemy in pairs(Heroes.InRadius(Entity.GetAbsOrigin(hero), radius, Entity.GetTeamNum(hero), ENEMY, true, true)) do
        if Entity.IsAlive(enemy) and not is_spell_immune(enemy)
            and Entity.GetHealth(enemy) + margin <= damage * NPC.GetMagicalArmorDamageMultiplier(enemy) then
            Ability.CastNoTarget(clap, false, false, false, ORDER_ID)
            state.busy_until = t + Ability.GetCastPoint(clap, true) + 0.1
            order_done(t)
            return true
        end
    end
    return false
end

---Командные предметы (версия 1.4): применяются, когда в радиусе предмета набралось нужное число союзных героев
---(считая себя) и рядом есть вражеский герой; лечащим нужен ещё и раненый союзник. Проверка 4 раза в секунду.
---@param hero CHero
---@param t number
---@return boolean
local function use_team_items(hero, t)
    if t < state.team_next then return false end
    state.team_next = t + 0.25
    if not can_act(hero) or t < state.busy_until or NPC.HasState(hero, MS.MODIFIER_STATE_MUTED) then return false end
    if ui.cond_invis:Get() and NPC.HasState(hero, MS.MODIFIER_STATE_INVISIBLE) then return false end
    local pos, team, mana = Entity.GetAbsOrigin(hero), Entity.GetTeamNum(hero), NPC.GetMana(hero)
    ---@type boolean?
    local fight = nil
    for i, def in ipairs(TEAM_ITEMS) do
        local need = ui.team[i]:Get()
        local item = need > 0 and NPC.GetItem(hero, def.name, true) or nil
        if item and Ability.IsCastable(item, mana) then
            if fight == nil then
                fight = false
                for _, enemy in pairs(Heroes.InRadius(pos, 1400, team, ENEMY, true, true)) do
                    if Entity.IsAlive(enemy) then fight = true; break end
                end
            end
            if not fight then return false end
            -- себя считаем отдельно: попадает ли локальный герой в Heroes.InRadius с TEAM_FRIEND, дока не говорит
            local allies = 1
            local hurt = Entity.GetHealth(hero) / math.max(Entity.GetMaxHealth(hero), 1) < 0.75
            for _, ally in pairs(Heroes.InRadius(pos, def.radius, team, FRIEND, true, true)) do
                if ally ~= hero and Entity.IsAlive(ally) then
                    allies = allies + 1
                    if Entity.GetHealth(ally) / math.max(Entity.GetMaxHealth(ally), 1) < 0.75 then hurt = true end
                end
            end
            if allies >= need and (hurt or not def.heal) then
                Ability.CastNoTarget(item, false, false, false, ORDER_ID)
                order_done(t)
                return true
            end
        end
    end
    return false
end

---Аварийный Primal Split: мало HP под уроном, большой урон за секунду или летящий снаряд способности.
---Проверяется 10 раз в секунду, работает без клавиши. true — ульта нажата.
---@param hero CHero
---@param t number
---@return boolean
local function emergency_split(hero, t)
    if not ui.em_enabled:Get() or t < state.em_next then return false end
    state.em_next = t + 0.1
    if not can_act(hero) or NPC.IsSilenced(hero) or t < state.busy_until then return false end

    local max_hp = math.max(Entity.GetMaxHealth(hero), 1)
    local recent = Hero.GetRecentDamage(hero)                    -- урон примерно за последнюю секунду
    local low = recent > 0 and Entity.GetHealth(hero) / max_hp * 100 <= ui.em_hp:Get()
    local burst = ui.em_burst:Get()
    local bursted = burst > 0 and recent / max_hp * 100 >= burst
    local dodge = t < state.em_dodge_until
    if not (low or bursted or dodge) then return false end

    if ui.em_heroes:Get() then
        local found = false
        for _, enemy in pairs(Heroes.InRadius(Entity.GetAbsOrigin(hero), 1500, Entity.GetTeamNum(hero), ENEMY, true, true)) do
            if Entity.IsAlive(enemy) then
                found = true
                break
            end
        end
        if not found then return false end
    end

    local ult = ready_ability(hero, AB.split)
    if not ult or not Humanizer.IsSafeToCastOrder() then return false end
    Ability.CastNoTarget(ult, false, false, false, ORDER_ID)
    state.busy_until = t + Ability.GetCastPoint(ult, true) + 0.1
    state.fast_scan_until = t + 3.0
    state.em_dodge_until = 0.0
    order_done(t)
    return true
end

--#endregion

--#region Управление брюлингами -----------------------------------------------------------------

-- Версия 1.11: всё новое лежит в одной таблице (у главной функции Lua предел в 200 локальных переменных).
local EX = {}

---Герой, которого сейчас бьют Brewmaster или брюлинги: цель скрипта и герои, по которым за последние 3 секунды отдавался приказ атаки.
---Такого героя Cyclone не поднимает (он стал бы неуязвимым) — кроме случаев из настройки «Cyclone по герою, которого бьём».
---@param enemy CHero
---@param t number
---@return boolean
function EX.is_focus(enemy, t)
    if enemy == state.target then return true end
    local last = state.attacked_recent[Entity.GetIndex(enemy)]
    return last ~= nil and t - last < 3.0
end

---Ближайший к точке вражеский герой, кроме основной цели, которого можно законтролить.
---@param hero CHero
---@param from Vector
---@param main CHero
---@param radius number
---@param t number
---@param near? Vector  версия 1.16: брать ближайшего к этой точке (цели комбо) и не дальше 900 от неё
---@return CHero?
local function find_secondary(hero, from, main, radius, t, near)
    local best, best_dist = nil, math.huge
    for _, enemy in pairs(Heroes.InRadius(from, radius, Entity.GetTeamNum(hero), ENEMY, true, true)) do
        if enemy ~= main and Entity.IsAlive(enemy) and not is_spell_immune(enemy) and not is_disabled(enemy)
            and not EX.is_focus(enemy, t) and not EX.linkens_blocks(enemy) then
            local dist = Entity.GetAbsOrigin(enemy):Distance2D(near or from)
            if dist < best_dist and (not near or dist <= 900) then best, best_dist = enemy, dist end
        end
    end
    return best
end

local KIND_LABEL = { earth = "Earth", storm = "Storm", fire = "Fire", void = "Void" }

---Брюлинг сейчас отступает по модулю побега (версия 1.4): режим включён клавишей и брюлинг отмечен в списке.
---@param brewling Brewling
---@return boolean
local function is_escaping(brewling)
    if not state.escape_on or state.broken.escape then return false end
    -- Void-брюлинга в меню нет с версии 1.13 (его нет в данных игры); если такой юнит всё же есть — отступает со всеми
    if brewling.kind == "void" then return true end
    local label = KIND_LABEL[brewling.kind]
    return label ~= nil and ui.esc_units:Get(label)
end

---Запоминает, что брюлинг занят кастом, чтобы приказ атаки не сбил анимацию.
---@param brewling Brewling
---@param ability CAbility
---@param t number
---@param victim? CNPC  версия 1.18: по кому каст — для журнала
local function brewling_cast_done(brewling, ability, t, victim)
    state.unit_next[brewling.index] = t + Ability.GetCastPoint(ability, true) + 0.15
    state.act = brewling.kind .. ": " .. Ability.GetName(ability) .. (victim and " -> " .. NPC.GetUnitName(victim) or "")
    order_done(t)
end

---Враг применяет канальную способность или телепортируется — его можно сбить станом.
---@param enemy CHero
---@param channel boolean  считать канальные способности
---@param teleport boolean считать TP
---@param cast_t? number   версия 1.16: считать и долгий замах; значение — текущее время
---@param need? number     сколько секунд нужно, чтобы сбить (по умолчанию 0.45): до конца замаха должно быть не меньше
---@return boolean
local function is_interruptible(enemy, channel, teleport, cast_t, need)
    if cast_t then
        local left = guarded("long_cast", EX.long_cast, enemy, cast_t)      -- ошибка разбора чужих способностей не ломает реакции
        if left and left >= (need or 0.45) then return true end     -- меньше — камень или Cyclone уже не успеют
    end
    if channel and NPC.IsChannellingAbility(enemy) then
        return true    -- по доке NPC.IsChannellingAbility не видит предметы — TP ловим ниже
    end
    if teleport then
        -- TP — канальный предмет item_tpscroll. isReal = false: искать во всех слотах, включая слот свитка.
        local tp = NPC.GetItem(enemy, TP_ITEM, false)
        if tp then
            return Ability.IsChannelling(tp)
        end
        -- свиток не найден — запасной признак: модификатор с "teleporting" в имени (имя не из доки — только поиск)
        for _, modifier in pairs(NPC.GetModifiers(enemy)) do
            if Modifier.GetName(modifier):find("teleporting", 1, true) then return true end
        end
    end
    return false
end

---Ближайший к точке вражеский герой в радиусе, которому можно сбить каст.
---Пропускает врагов, по которым сбивающий каст уже летит (interrupt_pending), чтобы не тратить два сразу.
---@param hero CHero
---@param from Vector
---@param radius number
---@param channel boolean
---@param teleport boolean
---@param t number
---@param focus_mode? integer  только для Cyclone: что можно сбивать герою, которого бьём (0 — ничего, 1 — TP, 2 — TP, каналы и долгие замахи)
---@param need? fun(dist: number): number  версия 1.16: за сколько секунд сбивающий каст сработает по врагу на таком расстоянии
---@return CHero? victim
---@return number distance
local function find_interrupt_target(hero, from, radius, channel, teleport, t, focus_mode, need)
    local best, best_dist = nil, math.huge
    for _, enemy in pairs(Heroes.InRadius(from, radius, Entity.GetTeamNum(hero), ENEMY, true, true)) do
        if Entity.IsAlive(enemy) and (state.interrupt_pending[Entity.GetIndex(enemy)] or 0) <= t
            and not is_spell_immune(enemy) then
            local by_channel, by_teleport, by_cast = channel, teleport, ui.sp_interrupt_casts:Get()
            if focus_mode and EX.is_focus(enemy, t) then
                by_channel, by_teleport, by_cast = channel and focus_mode == 2, teleport and focus_mode >= 1, by_cast and focus_mode == 2
            end
            local dist = Entity.GetAbsOrigin(enemy):Distance2D(from)
            if (by_channel or by_teleport or by_cast)
                and is_interruptible(enemy, by_channel, by_teleport, by_cast and t or nil, need and need(dist) + 0.05 or nil) then
                if dist < best_dist then best, best_dist = enemy, dist end
            end
        end
    end
    return best, best_dist
end

---У врага есть готовый свиток телепорта.
---@param enemy CHero
---@return boolean
local function can_teleport(enemy)
    local tp = NPC.GetItem(enemy, TP_ITEM, false)
    return tp ~= nil and Ability.GetCooldown(tp) <= 0
end

do
    -- Семейства призванных юнитов: IsSummoned = 1 в npc_units.json (снимок данных 2026-12-08). Имя юнита сравнивается
    -- без цифр уровня в конце (npc_dota_lycan_wolf3 -> npc_dota_lycan_wolf). Не взяты событийные юниты и постройки
    -- (надгробие, врата, портал). Эйдолоны: флаг в данных стоит только у lesser, остальные — [допущение].
    ---@type table<string, boolean>
    local SUMMONS = {}
    for _, name in ipairs({ "npc_dota_beastmaster_boar", "npc_dota_beastmaster_hawk", "npc_dota_beastmaster_thunderhide",
        "npc_dota_broodmother_spiderite", "npc_dota_broodmother_spiderling", "npc_dota_dark_troll_warlord_skeleton_warrior",
        "npc_dota_falconers_glove_hawk", "npc_dota_furion_treant", "npc_dota_furion_treant_large",
        "npc_dota_invoker_forged_spirit", "npc_dota_lesser_eidolon", "npc_dota_eidolon", "npc_dota_greater_eidolon",
        "npc_dota_dire_eidolon", "npc_dota_lycan_wolf", "npc_dota_lycan_spirit_wolf", "npc_dota_necronomicon_archer",
        "npc_dota_necronomicon_warrior", "npc_dota_visage_familiar", "npc_dota_warlock_golem",
        "npc_dota_warlock_major_imp", "npc_dota_warlock_minor_imp", "npc_dota_wraith_king_skeleton_warrior" }) do
        SUMMONS[name] = true
    end
    ---@type table<string, boolean>
    local summon_by_name = {}       -- имя юнита -> призванный ли (чтобы не разбирать строку каждый раз)

    ---@param npc CNPC
    ---@return boolean
    local function is_summon(npc)
        local name = NPC.GetUnitName(npc)
        local known = summon_by_name[name]
        if known == nil then
            known = SUMMONS[(name:gsub("_?%d+$", ""))] == true
            summon_by_name[name] = known
        end
        return known
    end

    ---Fire Pull: приказ с векторным наведением — в одном месте и с записью в журнал (версия 1.13). true — отдан.
    ---[допущение] При ручном применении игра шлёт два приказа подряд: VECTOR_TARGET_POSITION (30) и CAST_TARGET (6) —
    ---это видно в журнале матча 2026-12-08. Что лежит в их полях, дока не описывает, поэтому формат выбирается в
    ---меню: 0 — вектор (точка направления), затем каст по цели; 1 — то же, но в приказе вектора указана и цель;
    ---2 — каст, затем вектор; 3 — один приказ каста по цели с точкой направления.
    ---@param brewling Brewling   Fire
    ---@param pull CAbility
    ---@param victim CHero
    ---@param direction_point Vector  точка, в сторону которой тянуть (от цели)
    ---@param why string         причина для журнала
    ---@param t number
    ---@return boolean
    function EX.fire_pull(brewling, pull, victim, direction_point, why, t)
        local player = Players.GetLocal()
        if not player then return false end
        local npc = brewling.npc
        local UO, issuer = Enum.UnitOrder, Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY
        local format = state.pull_format or ui.sp_pull_format:Get()
        -- Версия 1.18: рывок — это два приказа в одном тике. Если спам-фильтр чита сейчас пропустит только один,
        -- ждём (до 0.3 с): приказ вектора без каста ничего не даёт. Не дождались — отдаём как раньше.
        local room = Humanizer.OrdersCanBeCastedThisTick()
        if format ~= 3 and type(room) == "number" and room < 2 then
            if not state.pull_wait or t - state.pull_wait > 1.0 then state.pull_wait = t end
            if t - state.pull_wait < 0.3 then return false end
        end
        state.pull_wait = nil
        if format == 3 then
            Player.PrepareUnitOrders(player, UO.DOTA_UNIT_ORDER_CAST_TARGET, victim, direction_point, pull, issuer, npc,
                false, false, false, false, ORDER_ID, true)
        else
            local function vector()
                Player.PrepareUnitOrders(player, UO.DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION, format == 1 and victim or nil,
                    direction_point, pull, issuer, npc, false, false, false, false, ORDER_ID, true)
            end
            if format ~= 2 then vector() end
            Ability.CastTarget(pull, victim, false, false, false, ORDER_ID)
            if format == 2 then vector() end
        end
        local from, to = Entity.GetAbsOrigin(npc), Entity.GetAbsOrigin(victim)
        log_line(string.format("fire_pull: %s (%s), format %d, vector point (%d, %d), target at (%d, %d), fire at (%d, %d), room %s, %.1f",
            NPC.GetUnitName(victim), why, format, math.floor(direction_point.x), math.floor(direction_point.y),
            math.floor(to.x), math.floor(to.y), math.floor(from.x), math.floor(from.y), tostring(room), t))
        brewling_cast_done(brewling, pull, t, victim)
        -- версия 1.14: дальность Fire Pull — 150, Fire часто ещё идёт к цели; в журнале 1.13 приказ повторялся через 0.3 с
        state.unit_next[brewling.index] = t + 0.6
        -- версия 1.15: запоминаем приказ — EX.pull_check проверит, куда цель уехала на самом деле
        -- версия 1.18: повтор приказа по той же цели, пока каста не было, — тот же рывок (считаем приказы и время);
        -- перерыв больше 1.5 с — уже новая попытка
        local last = state.pull_watch
        local first, count = t, 0
        if last and not last.cast and last.victim == victim and t - last.ordered < 1.5 then first, count = last.first, last.count end
        state.pull_watch = { ability = pull, npc = npc, victim = victim, point = direction_point, format = format, ordered = t,
            first = first, count = count + 1 }
        return true
    end

    ---Проверка своего Fire Pull (версия 1.15), каждый тик. Приказ с векторным наведением дока не описывает, а в журнале
    ---1.13–1.14 цель уезжала на длину рывка не в ту сторону. Здесь видно, куда она сдвинулась на деле: результат идёт в
    ---журнал, а если направление не совпало (больше 30°), скрипт сам берёт следующий формат приказа.
    ---@param t number
    function EX.pull_check(t)
        local watch = state.pull_watch
        if not watch then return end
        if not NPCs.Contains(watch.victim) or not NPCs.Contains(watch.npc) then
            state.pull_watch = nil
            return
        end
        if t - watch.ordered > 4.0 then
            -- версия 1.18: приказ так и не стал кастом — строка в журнал (в матче 2026-12-09 два таких случая прошли молча)
            if not watch.cast then
                log_line(string.format("fire_pull: no cast after %d order(s), first %.1f s ago, fire %d from the target, %.1f",
                    watch.count, t - watch.first, math.floor(Entity.GetAbsOrigin(watch.npc):Distance2D(Entity.GetAbsOrigin(watch.victim))), t))
            end
            state.pull_watch = nil
            return
        end
        if not watch.cast then
            if Ability.GetCooldown(watch.ability) > 0 then        -- способность ушла на кулдаун: каст состоялся
                watch.cast = t
                watch.from, watch.fire_from = Entity.GetAbsOrigin(watch.victim), Entity.GetAbsOrigin(watch.npc)
                watch.cursor = Input.GetWorldCursorPos()
            end
            return
        end
        if t < watch.cast + 0.7 then return end                   -- pull_duration 0.5 с из данных игры + запас
        state.pull_watch = nil
        local from, fire_from, cursor = watch.from, watch.fire_from, watch.cursor
        local to, fire_to = Entity.GetAbsOrigin(watch.victim), Entity.GetAbsOrigin(watch.npc)
        local dx, dy = to.x - from.x, to.y - from.y
        local moved = math.sqrt(dx * dx + dy * dy)
        local wanted = math.deg(math.atan(watch.point.y - from.y, watch.point.x - from.x)) % 360
        local actual = math.deg(math.atan(dy, dx)) % 360
        local off = math.abs((actual - wanted + 180) % 360 - 180)
        log_line(string.format("fire_pull result: format %d, moved %d at %d deg, wanted %d deg (off by %d), target (%d, %d) -> (%d, %d), fire (%d, %d) -> (%d, %d), cursor (%d, %d), cast %.1f s after the first of %d order(s), %.1f",
            watch.format, math.floor(moved), math.floor(actual), math.floor(wanted), math.floor(off),
            math.floor(from.x), math.floor(from.y), math.floor(to.x), math.floor(to.y),
            math.floor(fire_from.x), math.floor(fire_from.y), math.floor(fire_to.x), math.floor(fire_to.y),
            math.floor(cursor.x), math.floor(cursor.y), watch.cast - watch.first, watch.count, t))
        if moved < 150 then return end                             -- цель почти не сдвинулась: судить не о чем
        if off <= 30 then
            state.pull_good = watch.format
            return
        end
        -- Версия 1.16: формат 1 проверен в игре (журнал 1.15: расхождение 0°, и ручной каст игра шлёт так же).
        -- Промах с ним значит, что цель сдвинулась сама (свой рывок, чужой толчок) — формат не трогаем; промах с
        -- другим форматом — возвращаемся к проверенному.
        local verified = 1
        if watch.format == verified or not ui.sp_pull_auto:Get() or state.pull_good ~= nil then return end
        state.pull_setting = true
        pcall(function() ui.sp_pull_format:Set(verified) end)
        state.pull_setting = false
        state.pull_format = ui.sp_pull_format:Get() ~= verified and verified or nil    -- меню запись не приняло
        log_line(string.format("fire_pull: format %d pulled the wrong way, trying format %d", watch.format, verified))
    end

    ---Ближайшая своя башня не дальше limit от точки.
    ---@param hero CHero
    ---@param pos Vector
    ---@param limit number
    ---@return Vector?
    function EX.nearest_tower(hero, pos, limit)
        local best, best_dist = nil, limit
        for _, tower in pairs(Towers.GetAll()) do
            if Entity.IsAlive(tower) and Entity.IsSameTeam(tower, hero) then
                local dist = Entity.GetAbsOrigin(tower):Distance2D(pos)
                if dist < best_dist then best, best_dist = tower, dist end
            end
        end
        return best and Entity.GetAbsOrigin(best) or nil
    end

    ---Ближайший союзный герой не дальше limit от точки. Сам Brewmaster во время сплита не считается; брюлингов
    ---отсекаем по имени — на случай, если чит отдаёт их в списке героев (версия 1.13).
    ---@param hero CHero
    ---@param pos Vector
    ---@param limit number
    ---@return Vector?
    function EX.nearest_ally(hero, pos, limit)
        local best, best_dist = nil, limit
        for _, ally in pairs(Heroes.InRadius(pos, limit, Entity.GetTeamNum(hero), FRIEND, true, true)) do
            if ally ~= hero and Entity.IsAlive(ally) and not is_brewling_name(NPC.GetUnitName(ally)) then
                local dist = Entity.GetAbsOrigin(ally):Distance2D(pos)
                if dist < best_dist then best, best_dist = ally, dist end
            end
        end
        return best and Entity.GetAbsOrigin(best) or nil
    end

    ---Цель и точка чужого приказа — для журнала (версия 1.13): по ручному касту Fire Pull видно, что шлёт сама игра.
    ---@param data table
    ---@return string
    function EX.order_details(data)
        local target, point = "-", "-"
        if data.target then
            local ok, name = pcall(NPC.GetUnitName, data.target)
            target = ok and type(name) == "string" and name or "?"
            local ok_pos, where = pcall(Entity.GetAbsOrigin, data.target)
            if ok_pos and where then target = string.format("%s at (%d, %d)", target, math.floor(where.x), math.floor(where.y)) end
        end
        local position = data.position
        if position then
            local ok, x, y = pcall(function() return position.x, position.y end)
            if ok and type(x) == "number" and type(y) == "number" then point = string.format("(%d, %d)", math.floor(x), math.floor(y)) end
        end
        return string.format(", target=%s, pos=%s", target, point)
    end

    -- Dream Coil союзного Puck (версия 1.13). Имя способности и радиус обрыва — npc_abilities.json: puck_dream_coil,
    -- coil_break_radius; life — сколько секунд помним записанный центр (coil_duration не больше 6 с).
    local COIL = { ability = "puck_dream_coil", break_radius = 600, life = 8.0 }

    ---Запоминает центр катушки (вызывается из OnModifierCreate): модификатор способности Dream Coil появился не у
    ---героя — значит, у точки в центре катушки.
    ---@param entity CNPC
    ---@param modifier CModifier
    function EX.note_coil(entity, modifier)
        local ability = Modifier.GetAbility(modifier)
        if not ability or Ability.GetName(ability) ~= COIL.ability or Entity.IsHero(entity) then return end
        local pos, t = Entity.GetAbsOrigin(entity), GameRules.GetGameTime()
        local list = state.coil_centers
        list[#list + 1] = { pos = pos, time = t }
        if #list > 6 then table.remove(list, 1) end
        log_line(string.format("coil: centre recorded at (%d, %d), %.1f", math.floor(pos.x), math.floor(pos.y), t))
    end

    ---Модификатор Dream Coil союзника на враге (nil — враг не на привязи).
    ---@param enemy CHero
    ---@param hero CHero
    ---@return CModifier?
    local function coil_modifier(enemy, hero)
        for _, modifier in pairs(NPC.GetModifiers(enemy)) do
            local ability = Modifier.GetAbility(modifier)
            if ability and Ability.GetName(ability) == COIL.ability then
                local caster = Modifier.GetCaster(modifier)
                if caster and Entity.IsSameTeam(caster, hero) then return modifier end
            end
        end
        return nil
    end

    ---Центр катушки и откуда он взят; nil — узнать не удалось.
    ---@param enemy CHero
    ---@param modifier CModifier
    ---@param enemy_pos Vector
    ---@param t number
    ---@return Vector? center
    ---@return string source
    local function coil_center(enemy, modifier, enemy_pos, t)
        local owner = Modifier.GetAuraOwner(modifier)
        if owner and owner ~= enemy and not Entity.IsHero(owner) then return Entity.GetAbsOrigin(owner), "aura owner" end
        local caster = Modifier.GetCaster(modifier)
        if caster and caster ~= enemy and not Entity.IsHero(caster) then return Entity.GetAbsOrigin(caster), "caster" end
        local best, best_dist = nil, COIL.break_radius + 100
        for _, coil in ipairs(state.coil_centers) do
            if t - coil.time <= COIL.life then
                local dist = coil.pos:Distance2D(enemy_pos)
                if dist < best_dist then best, best_dist = coil.pos, dist end
            end
        end
        if best then return best, "recorded" end
        return nil, string.format("unknown (aura owner %s, caster %s)", owner and "is a hero" or "none", caster and "is a hero" or "none")
    end

    ---Куда тянуть врага на привязи (версия 1.15): как можно ближе к направлению на союзников (prefer), но так, чтобы
    ---после рывка он оказался за радиусом обрыва; без союзников — от центра наружу. nil — порвать нельзя.
    ---@param center Vector
    ---@param enemy_pos Vector
    ---@param length number     длина рывка
    ---@param prefer Vector?    союзный герой или своя башня рядом
    ---@param fire_pos Vector   где стоит Fire (на случай, если враг стоит в самом центре катушки)
    ---@return Vector? point
    ---@return string how
    local function coil_point(center, enemy_pos, length, prefer, fire_pos)
        local need = COIL.break_radius + 30
        ---@param angle number
        ---@return Vector?
        local function ends_outside(angle)
            local x, y = enemy_pos.x + math.cos(angle) * length, enemy_pos.y + math.sin(angle) * length
            local dx, dy = x - center.x, y - center.y
            if dx * dx + dy * dy >= need * need then return Vector(x, y, enemy_pos.z) end
            return nil
        end
        if prefer then
            local want = math.atan(prefer.y - enemy_pos.y, prefer.x - enemy_pos.x)
            for step = 0, 12 do                      -- от направления на союзников в обе стороны, шаг 15°
                for _, sign in ipairs(step == 0 and { 1 } or { 1, -1 }) do
                    local point = ends_outside(want + sign * step * math.rad(15))
                    if point then
                        return point, step == 0 and "towards allies" or string.format("%d deg off allies", step * 15)
                    end
                end
            end
            return nil, "cannot break"
        end
        local from = center:Distance2D(enemy_pos) > 1 and center or fire_pos
        local point = ends_outside(math.atan(enemy_pos.y - from.y, enemy_pos.x - from.x))
        if point then return point, "outward" end
        return nil, "cannot break"
    end

    ---Fire рвёт Dream Coil союзного Puck (версия 1.13): врага на привязи в досягаемости Fire Pull тянет от центра
    ---катушки наружу, если после рывка тот окажется за радиусом обрыва. true — приказ отдан.
    ---@param brewling Brewling   Fire
    ---@param hero CHero
    ---@param pull CAbility
    ---@param pos Vector          где стоит Fire
    ---@param t number
    ---@return boolean
    function EX.coil_pull(brewling, hero, pull, pos, t)
        local reach = cast_range(pull, RANGE.pull) + 50
        local length = PULL_DISTANCE[Ability.GetLevel(pull)] or PULL_DISTANCE[#PULL_DISTANCE]
        local my_hull = NPC.GetHullRadius(brewling.npc)
        for _, enemy in pairs(Heroes.InRadius(pos, reach + 150, Entity.GetTeamNum(hero), ENEMY, true, true)) do
            if Entity.IsAlive(enemy) and not is_spell_immune(enemy) and not EX.linkens_blocks(enemy) then
                local enemy_pos = Entity.GetAbsOrigin(enemy)
                local in_reach = pos:Distance2D(enemy_pos) - my_hull - NPC.GetHullRadius(enemy) <= reach
                local modifier = in_reach and coil_modifier(enemy, hero) or nil
                if modifier then
                    local center, source = coil_center(enemy, modifier, enemy_pos, t)
                    local radius = center and center:Distance2D(enemy_pos) or 0
                    local point, how = nil, "cannot break"
                    if center then
                        -- версия 1.15: по возможности — в сторону союзного героя или своей башни
                        local prefer = EX.nearest_ally(hero, enemy_pos, 1500) or EX.nearest_tower(hero, enemy_pos, 1500)
                        point, how = coil_point(center, enemy_pos, length, prefer, pos)
                    end
                    if point then
                        return EX.fire_pull(brewling, pull, enemy, point,
                            string.format("break Dream Coil, centre by %s, %s", source, how), t)
                    elseif t - state.coil_logged > 2.0 then
                        state.coil_logged = t
                        log_line(string.format("coil: %s is leashed, no pull: centre %s, %d from it, pull %d, %.1f",
                            NPC.GetUnitName(enemy), source, math.floor(radius), length, t))
                    end
                end
            end
        end
        return false
    end

    ---Долгий замах врага (версия 1.16): способность в фазе каста с замахом от 0.8 с. Возвращает, сколько секунд до
    ---срабатывания (считая от момента, когда замах замечен), и имя способности; nil — такого замаха нет.
    ---@param enemy CHero
    ---@param t number
    ---@return number? left
    ---@return string? name
    function EX.long_cast(enemy, t)
        local index = Entity.GetIndex(enemy)
        for i = 0, 9 do
            local ability = NPC.GetAbilityByIndex(enemy, i)
            if ability and Ability.IsInAbilityPhase(ability) then
                local point = Ability.GetCastPoint(ability, true)
                if point >= 0.8 then
                    local name = Ability.GetName(ability)
                    local seen = state.cast_seen[index]
                    if not seen or seen.name ~= name or t - seen.time > point + 0.5 then
                        seen = { name = name, time = t }
                        state.cast_seen[index] = seen
                    end
                    return seen.time + point - t, name
                end
            end
        end
        return nil, nil
    end

    ---Запоминает начало долгих замахов у врагов рядом с брюлингами (версия 1.16) — сразу, даже когда сбивать пока
    ---нечем: иначе способность, вышедшая с кулдауна посреди чужого замаха, считала бы его только что начатым.
    ---@param hero CHero
    ---@param t number
    function EX.watch_casts(hero, t)
        local first = state.brewlings[1]
        if not first or not ui.sp_interrupt_casts:Get() then return end
        for _, enemy in pairs(Heroes.InRadius(Entity.GetAbsOrigin(first.npc), 2000, Entity.GetTeamNum(hero), ENEMY, true, true)) do
            if Entity.IsAlive(enemy) then EX.long_cast(enemy, t) end
        end
    end

    ---Dispel Magic в эту точку не заденет врага, поднятого своим Cyclone (версия 1.16): иначе тот упал бы раньше срока.
    ---@param hero CHero
    ---@param point Vector
    ---@return boolean
    function EX.dispel_safe(hero, point)
        if not ui.sp_dispel_keep:Get() then return true end
        for _, enemy in pairs(Heroes.InRadius(point, DISPEL_RADIUS + 50, Entity.GetTeamNum(hero), ENEMY, true, true)) do
            if Entity.IsAlive(enemy) then
                for _, modifier in pairs(NPC.GetModifiers(enemy)) do
                    local ability = Modifier.GetAbility(modifier)
                    if ability and Ability.GetName(ability) == AB.cyclone then return false end
                end
            end
        end
        return true
    end

    -- Отложенные удары врага по области (версия 1.16): способность -> радиус и задержка из npc_abilities.json
    -- (invoker_sun_strike: area_of_effect, delay; kunkka_torrent, bloodseeker_blood_bath, pugna_nether_blast: radius,
    -- delay). Удары с задержкой короче 0.8 с не взяты: вытащить из-под них не успеть.
    ---@type table<string, {radius: number, delay: number}>
    local STRIKES = {
        invoker_sun_strike = { radius = 175, delay = 1.7 },
        kunkka_torrent = { radius = 250, delay = 1.6 },
        bloodseeker_blood_bath = { radius = 600, delay = 2.6 },
        pugna_nether_blast = { radius = 400, delay = 0.8 },
    }

    ---Запоминает отложенный удар врага (вызывается из OnModifierCreate): модификатор такой способности появился не
    ---у героя — значит, у точки удара.
    ---@param entity CNPC
    ---@param modifier CModifier
    ---@param hero CHero
    function EX.note_strike(entity, modifier, hero)
        local ability = Modifier.GetAbility(modifier)
        local strike = ability and STRIKES[Ability.GetName(ability)] or nil
        if not ability or not strike or Entity.IsHero(entity) then return end
        local caster = Modifier.GetCaster(modifier)
        if not caster or Entity.IsSameTeam(caster, hero) then return end
        local pos, t = Entity.GetAbsOrigin(entity), GameRules.GetGameTime()
        local list = state.strikes
        list[#list + 1] = { pos = pos, radius = strike.radius, lands = t + strike.delay, name = Ability.GetName(ability) }
        if #list > 8 then table.remove(list, 1) end
        log_line(string.format("strike: %s at (%d, %d), lands in %.1f s, %.1f", Ability.GetName(ability),
            math.floor(pos.x), math.floor(pos.y), strike.delay, t))
    end

    -- Версия 1.19: Chronosphere. Имя способности, радиус (500; талант даёт +125) и длительность (до 4.75 с) — из
    -- npc_abilities.json, имя юнита-«точки» npc_dota_thinker — из npc_units.json (снимок данных 2026-12-08). Имени
    -- модификатора «заморозки» в данных нет: пойманного узнаём по модификатору этой способности от вражеского
    -- кастера, купол — по такому же модификатору у юнита-«точки». keep_out — ближе к центру Storm не подходит.
    local CHRONO = { ability = "faceless_void_chronosphere", thinker = "npc_dota_thinker", radius = 500, keep_out = 700, duration = 4.75 }

    ---Запоминает вражеский купол (вызывается из OnModifierCreate): модификатор Chronosphere появился у «точки».
    ---У замороженных крипов и брюлингов модификатор той же способности тоже есть — они не центр купола.
    ---@param entity CNPC
    ---@param modifier CModifier
    ---@param hero CHero
    function EX.note_chrono(entity, modifier, hero)
        local ability = Modifier.GetAbility(modifier)
        if not ability or Ability.GetName(ability) ~= CHRONO.ability or NPC.GetUnitName(entity) ~= CHRONO.thinker then return end
        local caster = Modifier.GetCaster(modifier)
        if not caster or Entity.IsSameTeam(caster, hero) then return end
        ---@cast caster CNPC
        local pos, t = Entity.GetAbsOrigin(entity), GameRules.GetGameTime()
        state.chrono = { pos = pos, time = t, caster = caster }
        log_line(string.format("chrono: sphere of %s at (%d, %d), %.1f", NPC.GetUnitName(caster), math.floor(pos.x), math.floor(pos.y), t))
    end

    ---Storm поднимает Faceless Void в Cyclone, когда тот накрыл Chronosphere союзного героя или нашего брюлинга
    ---(версия 1.19): в Cyclone Void не атакует. true — приказ отдан: каст или шаг к Void.
    ---[допущение] Что Cyclone действует на Void внутри его купола и что у пойманного висит модификатор именно
    ---способности Chronosphere, нет ни в доке API, ни в данных игры. Запасной признак пойманного: купол известен, а
    ---союзник оглушён и стоит внутри него. В игре не проверено.
    ---@param brewling Brewling   Storm
    ---@param hero CHero
    ---@param cyclone CAbility
    ---@param pos Vector          где стоит Storm
    ---@param t number
    ---@return boolean
    function EX.chrono_save(brewling, hero, cyclone, pos, t)
        if t < state.chrono_next then return false end
        state.chrono_next = t + 0.1
        local zone = state.chrono
        if zone and t - zone.time > CHRONO.duration + 0.5 then
            zone, state.chrono = nil, nil
        end

        ---Кто держит юнита в куполе: вражеский кастер модификатора Chronosphere на нём.
        ---@param unit CNPC
        ---@return CNPC?
        local function holder(unit)
            for _, modifier in pairs(NPC.GetModifiers(unit)) do
                local ability = Modifier.GetAbility(modifier)
                if ability and Ability.GetName(ability) == CHRONO.ability then
                    local caster = Modifier.GetCaster(modifier)
                    if caster and not Entity.IsSameTeam(caster, hero) then
                        ---@cast caster CNPC
                        return caster
                    end
                end
            end
            if zone and NPC.IsStunned(unit) and Entity.GetAbsOrigin(unit):Distance2D(zone.pos) <= CHRONO.radius then return zone.caster end
            return nil
        end

        ---@type CNPC?, CNPC?
        local void, saved = nil, nil
        for _, ally in pairs(Heroes.InRadius(pos, 2500, Entity.GetTeamNum(hero), FRIEND, true, true)) do
            if not void and ally ~= hero and Entity.IsAlive(ally) and not is_brewling_name(NPC.GetUnitName(ally)) then
                void, saved = holder(ally), ally
            end
        end
        for _, other in ipairs(state.brewlings) do
            if not void and other ~= brewling and Entity.IsAlive(other.npc) then
                void, saved = holder(other.npc), other.npc
            end
        end
        if not void or not saved or not NPCs.Contains(void) or not Entity.IsAlive(void) then return false end
        -- Void под иммунитетом к магии или уже поднят (неуязвим); под Linken's Sphere — по общей настройке брюлингов
        if is_spell_immune(void) or NPC.IsLinkensProtected(void) and ui.sp_linkens:Get() ~= 0 then return false end
        local void_pos = Entity.GetAbsOrigin(void)
        local gap = pos:Distance2D(void_pos) - cast_range(cyclone, RANGE.cyclone)
        if gap <= 0 then
            Ability.CastTarget(cyclone, void, false, false, false, ORDER_ID)
            log_line(string.format("chrono: Cyclone on %s to save %s, %.1f", NPC.GetUnitName(void), NPC.GetUnitName(saved), t))
            brewling_cast_done(brewling, cyclone, t, void)
            return true
        end
        -- Подойти можно, только если известно, где купол, и путь его не задевает: внутри купола Storm замрёт сам.
        local walk = gap + 60
        if not zone or walk > ui.sp_cyclone_walk:Get() then return false end
        local steps = math.max(math.ceil(walk / 100), 1)
        for i = 1, steps do
            if pos:Extend2D(void_pos, walk * i / steps):Distance2D(zone.pos) < CHRONO.keep_out then return false end
        end
        NPC.MoveTo(brewling.npc, pos:Extend2D(void_pos, walk), false, false, false, false, ORDER_ID, true)
        state.unit_next[brewling.index] = t + 0.2
        state.unit_attack[brewling.index] = nil
        state.storm_busy_until = t + 0.5         -- пока идёт к Void, комбо не разворачивает его приказом атаки
        state.act = "storm: walk to lift " .. NPC.GetUnitName(void)
        order_done(t)
        return true
    end

    ---Точка, куда уходить от врага (версия 1.16): по возможности к своей башне, иначе прочь от врага, и так, чтобы на
    ---пути не было деревьев и непроходимых мест. nil — все направления перекрыты.
    ---@param hero CHero
    ---@param pos Vector
    ---@param threat_pos Vector
    ---@param distance number
    ---@return Vector?
    function EX.escape_point(hero, pos, threat_pos, distance)
        local base = math.atan(pos.y - threat_pos.y, pos.x - threat_pos.x)
        ---@type number[]
        local angles = {}
        local tower = EX.nearest_tower(hero, pos, 6000)
        if tower then
            -- своя башня примерно в стороне «прочь от врага» (не дальше 80°) — сначала пробуем к ней
            local to_tower = math.atan(tower.y - pos.y, tower.x - pos.x)
            if math.abs((to_tower - base + math.pi) % (2 * math.pi) - math.pi) <= math.rad(80) then angles[1] = to_tower end
        end
        for _, turn in ipairs({ 0, 25, -25, 50, -50, 75, -75, 100, -100 }) do
            angles[#angles + 1] = base + math.rad(turn)
        end
        for _, angle in ipairs(angles) do
            local clear = true
            for step = 150, distance, 150 do
                local point = Vector(pos.x + math.cos(angle) * step, pos.y + math.sin(angle) * step, pos.z)
                if not GridNav.IsTraversable(point, 1, 2) or #Trees.InRadius(point, 100, true) > 0 then
                    clear = false
                    break
                end
            end
            if clear then return Vector(pos.x + math.cos(angle) * distance, pos.y + math.sin(angle) * distance, pos.z) end
        end
        return nil
    end

    ---Сейв союзника (версия 1.15): Fire Pull применяется и на своих (AbilityUnitTargetTeam = BOTH в данных игры).
    ---Когда спасать: (1) у союзного героя мало здоровья и рядом вражеский герой; (2) он оглушён, в хексе или в
    ---корнях рядом с вражеским героем, а здоровья не больше 75%. Куда: от средней точки врагов; если своя башня
    ---примерно в той же стороне (не дальше 75° от «прочь») — к ней. Кого не трогаем: читающего заклинание или TP,
    ---неуязвимого и того, кого держит вражеский Dream Coil (привязь порвалась бы: стан и урон по союзнику).
    ---true — приказ отдан: рывок или шаг к союзнику.
    ---@param brewling Brewling   Fire
    ---@param hero CHero
    ---@param pull CAbility
    ---@param pos Vector          где стоит Fire
    ---@param t number
    ---@return boolean
    function EX.save_ally(brewling, hero, pull, pos, t)
        if t < state.save_next then return false end
        state.save_next = t + 0.2
        local team = Entity.GetTeamNum(hero)
        local reach = cast_range(pull, RANGE.pull) + 50
        local walk, radius = ui.sp_save_walk:Get(), ui.sp_save_radius:Get()
        local my_hull = NPC.GetHullRadius(brewling.npc)
        local length = PULL_DISTANCE[Ability.GetLevel(pull)] or PULL_DISTANCE[#PULL_DISTANCE]
        for _, ally in pairs(Heroes.InRadius(pos, reach + walk + 150, team, FRIEND, true, true)) do
            if ally ~= hero and Entity.IsAlive(ally) and not is_brewling_name(NPC.GetUnitName(ally))
                and not NPC.HasState(ally, MS.MODIFIER_STATE_INVULNERABLE)
                and (ui.sp_save_channel:Get() or not NPC.IsChannellingAbility(ally))
                and (state.saved[Entity.GetIndex(ally)] or 0) <= t then
                local ally_pos = Entity.GetAbsOrigin(ally)
                local sum_x, sum_y, count = 0, 0, 0
                for _, enemy in pairs(Heroes.InRadius(ally_pos, radius, team, ENEMY, true, true)) do
                    if Entity.IsAlive(enemy) then
                        local p = Entity.GetAbsOrigin(enemy)
                        sum_x, sum_y, count = sum_x + p.x, sum_y + p.y, count + 1
                    end
                end
                local hp = Entity.GetHealth(ally) / math.max(Entity.GetMaxHealth(ally), 1) * 100
                local why = nil
                -- версия 1.16: союзник стоит в области отложенного удара врага — вытаскиваем, пока удар не сработал
                ---@type {pos: Vector, radius: number, lands: number, name: string}?
                local zone = nil
                if ui.sp_save_zones:Get() then
                    for _, strike in ipairs(state.strikes) do
                        local left = strike.lands - t
                        local inside = ally_pos:Distance2D(strike.pos)
                        -- рывок идёт от центра области: тянем, только если он вынесет союзника за её край
                        if left >= 0.3 and left <= 3.0 and inside <= strike.radius + 30
                            and inside + length >= strike.radius + 50 then
                            zone = strike
                        end
                    end
                end
                if zone then
                    why = "strike " .. zone.name
                elseif count > 0 and hp <= ui.sp_save_hp:Get() then
                    why = "low health"
                elseif count > 0 and hp <= ui.sp_save_disabled_hp:Get() and ui.sp_save_disabled:Get()
                    and (is_disabled(ally) or NPC.HasState(ally, MS.MODIFIER_STATE_ROOTED)) then
                    why = "disabled"
                end
                -- привязь вражеского Dream Coil: модификатор той же способности, кастер — не из своей команды
                if why then
                    for _, modifier in pairs(NPC.GetModifiers(ally)) do
                        local ability = Modifier.GetAbility(modifier)
                        local caster = ability and Ability.GetName(ability) == COIL.ability and Modifier.GetCaster(modifier) or nil
                        if caster and not Entity.IsSameTeam(caster, hero) then why = nil end
                    end
                end
                if why then
                    local edge = pos:Distance2D(ally_pos) - my_hull - NPC.GetHullRadius(ally)
                    if edge <= reach then
                        local away_x, away_y = ally_pos.x - pos.x, ally_pos.y - pos.y
                        if zone and ally_pos:Distance2D(zone.pos) > 1 then
                            away_x, away_y = ally_pos.x - zone.pos.x, ally_pos.y - zone.pos.y      -- из области удара — от её центра
                        elseif count > 0 then
                            away_x, away_y = ally_pos.x - sum_x / count, ally_pos.y - sum_y / count
                        end
                        if away_x * away_x + away_y * away_y < 1 then away_x, away_y = ally_pos.x - pos.x, ally_pos.y - pos.y end
                        local angle = math.atan(away_y, away_x)
                        local tower = not zone and EX.nearest_tower(hero, ally_pos, 2500) or nil
                        if tower then
                            local to_tower = math.atan(tower.y - ally_pos.y, tower.x - ally_pos.x)
                            if math.abs((to_tower - angle + math.pi) % (2 * math.pi) - math.pi) <= math.rad(75) then angle = to_tower end
                        end
                        local point = Vector(ally_pos.x + math.cos(angle) * length, ally_pos.y + math.sin(angle) * length, ally_pos.z)
                        -- версия 1.18: отметку «спасён» ставим, только когда приказ действительно отдан
                        if not EX.fire_pull(brewling, pull, ally, point, "save ally, " .. why, t) then return false end
                        state.saved[Entity.GetIndex(ally)] = t + 3.0
                        return true
                    elseif edge <= reach + walk then
                        -- до союзника несколько шагов: подходим (brewling_move объявлена ниже, поэтому приказ здесь)
                        NPC.MoveTo(brewling.npc, pos:Extend2D(ally_pos, edge - reach + 30), false, false, false, false, ORDER_ID, true)
                        state.unit_next[brewling.index] = t + 0.3
                        state.unit_attack[brewling.index] = nil
                        state.act = "fire: walk to save " .. NPC.GetUnitName(ally)
                        order_done(t)
                        return true
                    end
                end
            end
        end
        return false
    end

    ---Телепорт этого врага есть кому сбить и без камня: у Storm готов Cyclone, враг в его досягаемости, и сбивать
    ---ему TP через Cyclone разрешено (версия 1.14). Тогда камень под TP беречь незачем.
    ---@param enemy CHero
    ---@param t number
    ---@return boolean
    function EX.cyclone_covers(enemy, t)
        if not ui.sp_cyclone_interrupt:Get() or NPC.IsLinkensProtected(enemy) then return false end
        if ui.sp_cyclone_focus:Get() == 0 and EX.is_focus(enemy, t) then return false end
        local enemy_pos = Entity.GetAbsOrigin(enemy)
        for _, other in ipairs(state.brewlings) do
            if other.kind == "storm" and can_act(other.npc) then
                local cyclone = auto_ability(other.npc, AB.cyclone)
                if cyclone and Entity.GetAbsOrigin(other.npc):Distance2D(enemy_pos) <= cast_range(cyclone, RANGE.cyclone) + 200 then
                    return true
                end
            end
        end
        return false
    end

    ---Враг под Linken's Sphere, и настройка запрещает просто кидать в неё способности брюлингов (версия 1.12).
    ---@param victim CHero
    ---@return boolean
    function EX.linkens_blocks(victim)
        return ui.sp_linkens:Get() ~= 0 and NPC.IsLinkensProtected(victim)
    end

    ---Можно ли сейчас кидать во врага камень Earth (версия 1.12). Под Linken's Sphere — по настройке: всё равно;
    ---не кидать; только вслед за Cyclone, который сбивает сферу, — и так, чтобы камень долетел после него.
    ---@param victim CHero
    ---@param dist number
    ---@param boulder CAbility
    ---@param t number
    ---@return boolean
    function EX.boulder_allowed(victim, dist, boulder, t)
        if not EX.linkens_blocks(victim) then return true end
        local pop = ui.sp_linkens:Get() == 2 and state.linkens_pop[Entity.GetIndex(victim)] or nil
        if not pop or t > pop + 1.0 then return false end
        -- [допущение] сфера поглощает Cyclone в конце его замаха, а камень — когда он долетел
        return t + Ability.GetCastPoint(boulder, true) + dist / BOULDER_SPEED >= pop + 0.1
    end

    ---Storm сбивает врагу Linken's Sphere через Cyclone — только если следом готов камень Earth (версия 1.12).
    ---true — приказ отдан.
    ---@param brewling Brewling   Storm
    ---@param victim CHero
    ---@param pos Vector          где стоит Storm
    ---@param t number
    ---@return boolean
    function EX.pop_linkens(brewling, victim, pos, t)
        if ui.sp_linkens:Get() ~= 2 or not NPC.IsLinkensProtected(victim) or is_spell_immune(victim) then return false end
        local index = Entity.GetIndex(victim)
        local pending = state.linkens_pop[index]
        if pending and t < pending + 1.0 then return false end       -- Cyclone в эту сферу уже брошен
        local cyclone = auto_ability(brewling.npc, AB.cyclone)
        local victim_pos = Entity.GetAbsOrigin(victim)
        if not cyclone or pos:Distance2D(victim_pos) > cast_range(cyclone, RANGE.cyclone) then return false end
        -- следом нужен камень: Earth с готовым Hurl Boulder, который достаёт до врага
        local follow = false
        for _, other in ipairs(state.brewlings) do
            if other.kind == "earth" and can_act(other.npc) then
                local boulder = auto_ability(other.npc, AB.boulder)
                if boulder and Entity.GetAbsOrigin(other.npc):Distance2D(victim_pos) <= cast_range(boulder, RANGE.boulder) then
                    follow = true
                end
            end
        end
        if not follow then return false end
        Ability.CastTarget(cyclone, victim, false, false, false, ORDER_ID)
        local turn = NPC.GetTimeToFace(brewling.npc, victim)
        if type(turn) ~= "number" or turn < 0 then turn = 0.0 end
        state.linkens_pop[index] = t + math.min(turn, 0.5) + Ability.GetCastPoint(cyclone, true)
        log_line(string.format("linkens: Cyclone breaks Linken's Sphere of %s, the boulder follows, %.1f", NPC.GetUnitName(victim), t))
        brewling_cast_done(brewling, cyclone, t)
        return true
    end

    ---Storm: Dispel Magic по вражеским призванным существам (опрос раз в 0.3 с). true — приказ отдан.
    ---Точка каста — у того призванного, вокруг которого (в области Dispel Magic) их больше всего.
    ---@param brewling Brewling
    ---@param hero CHero
    ---@param dispel CAbility
    ---@param pos Vector
    ---@param t number
    ---@return boolean
    function EX.dispel_summons(brewling, hero, dispel, pos, t)
        if t < state.summons_next then return false end
        state.summons_next = t + 0.3
        local range = cast_range(dispel, RANGE.dispel)
        ---@type Vector[]
        local found = {}
        for _, unit in pairs(NPCs.InRadius(pos, range + DISPEL_RADIUS, Entity.GetTeamNum(hero), ENEMY, true, true)) do
            if Entity.IsAlive(unit) and is_summon(unit) and not NPC.HasState(unit, MS.MODIFIER_STATE_INVULNERABLE) then
                found[#found + 1] = Entity.GetAbsOrigin(unit)
            end
        end
        local need = ui.sp_summons_min:Get()
        if #found < need then return false end
        local best_point, best_count = nil, 0
        for _, center in ipairs(found) do
            local point = pos:Extend2D(center, math.min(pos:Distance2D(center), range))
            local count = count_within(found, point, DISPEL_RADIUS)
            if count > best_count then best_point, best_count = point, count end
        end
        if not best_point or best_count < need or not EX.dispel_safe(hero, best_point) then return false end
        Ability.CastPosition(dispel, best_point, false, false, false, ORDER_ID, true)
        brewling_cast_done(brewling, dispel, t)
        return true
    end

    ---Сколько секунд осталось врагу до конца телепорта; nil — он не телепортируется или время узнать не удалось.
    ---Берётся меньшее из двух: по началу канала свитка и по времени жизни модификатора телепорта.
    ---@param enemy CHero
    ---@param t number
    ---@return number?
    local function tp_remaining(enemy, t)
        local left = nil
        local tp = NPC.GetItem(enemy, TP_ITEM, false)
        if tp and Ability.IsChannelling(tp) then
            local started = Ability.GetChannelStartTime(tp)
            local channel = NPC.GetItem(enemy, SPLIT.bot2, true) and SPLIT.tp_channel_bot2 or SPLIT.tp_channel
            if type(started) == "number" and started > 0 and t >= started and t - started < channel then
                left = channel - (t - started)
            end
        end
        -- имя модификатора не из доки: ищем по подстроке, как в is_interruptible
        for _, modifier in pairs(NPC.GetModifiers(enemy)) do
            if Modifier.GetName(modifier):find("teleporting", 1, true) then
                local by_modifier = Modifier.GetDieTime(modifier) - t
                if by_modifier > 0 and by_modifier < 10 and (not left or by_modifier < left) then left = by_modifier end
            end
        end
        return left
    end

    ---Через сколько секунд после приказа Primal Split брюлинг собьёт каст врагу на расстоянии dist и чем;
    ---nil — нечем или не дотянуться.
    ---@param ult CAbility
    ---@param enemy CHero
    ---@param dist number
    ---@param t number
    ---@return number? seconds
    ---@return string how
    local function interrupt_time(ult, enemy, dist, t)
        local base = Ability.GetCastPoint(ult, true) + SPLIT.delay + SPLIT.react
        local best, how = nil, "-"
        -- версия 1.12: враг под Linken's Sphere — нужны оба: Cyclone сбивает сферу, каст сбивает камень, летящий следом
        -- (ещё один период реакций, и камень не раньше, чем через 0.1 с после Cyclone)
        if NPC.IsLinkensProtected(enemy) then
            if ui.sp_linkens:Get() == 2 and ui.sp_boulder_tp:Get() and allowed(AB.boulder) and dist <= RANGE.boulder
                and ui.sp_cyclone_interrupt:Get() and allowed(AB.cyclone) and dist <= RANGE.cyclone then
                return base + SPLIT.react + math.max(SPLIT.boulder_point + dist / BOULDER_SPEED, SPLIT.cyclone_point + 0.1),
                    "cyclone+boulder"
            end
            return nil, "linkens"
        end
        -- Earth: камень летит со скоростью BOULDER_SPEED
        if ui.sp_boulder_tp:Get() and allowed(AB.boulder) and dist <= RANGE.boulder then
            best, how = base + SPLIT.boulder_point + dist / BOULDER_SPEED, "boulder"
        end
        -- Storm: Cyclone действует сразу после замаха; героя, которого бьём, — только если это разрешено в меню
        if ui.sp_cyclone_interrupt:Get() and allowed(AB.cyclone) and dist <= RANGE.cyclone
            and (ui.sp_cyclone_focus:Get() >= 1 or not EX.is_focus(enemy, t)) then
            local by_cyclone = base + SPLIT.cyclone_point
            if not best or by_cyclone < best then best, how = by_cyclone, "cyclone" end
        end
        return best, how
    end

    ---У героя есть готовый предмет из комбо, который сам сбивает каст цели (стан, хекс) и достаёт до неё:
    ---тогда ульту ради этого не тратим — предмет применит шаг комбо «Disables and buffs».
    ---@param hero CHero
    ---@param dist number
    ---@param t number
    ---@return boolean
    local function has_interrupt_item(hero, dist, t)
        if not ui.combo_order:Get("Disables and buffs") or NPC.HasState(hero, MS.MODIFIER_STATE_MUTED) then return false end
        refresh_inventory(hero, t)      -- кэш предметов обновляет комбо, а эта проверка идёт раньше него
        local mana = NPC.GetMana(hero)
        for _, owned in ipairs(state.inventory) do
            if owned.def.interrupts and item_ready(owned.item, mana) and dist <= owned.def.range + 50 then return true end
        end
        return false
    end

    ---Primal Split ради сбития TP (версия 1.11). Опрос 10 раз в секунду. true — ульта нажата.
    ---@param hero CHero
    ---@param key_down boolean  клавиша комбо зажата
    ---@param t number
    ---@return boolean
    function EX.tp_split(hero, key_down, t)
        local mode = ui.tp_split:Get()
        if mode == 0 or t < state.tps_next then return false end
        state.tps_next = t + 0.1
        if mode ~= 3 and not key_down then return false end
        -- каст врагу сбивают авто-реакции брюлингов: без них ульта ушла бы впустую
        if not ui.sp_enabled:Get() or not ui.sp_react:Get() then return false end
        if not can_act(hero) or NPC.IsSilenced(hero) or t < state.busy_until then return false end
        local ult = ready_ability(hero, AB.split)
        if not ult or not Humanizer.IsSafeToCastOrder() then return false end

        local pos = Entity.GetAbsOrigin(hero)
        local reserve = ui.tp_reserve:Get() / 1000
        for _, enemy in pairs(Heroes.InRadius(pos, RANGE.boulder, Entity.GetTeamNum(hero), ENEMY, true, true)) do
            if Entity.IsAlive(enemy) and (mode ~= 1 or enemy == state.target) and not is_spell_immune(enemy) then
                local left = tp_remaining(enemy, t)
                if left then
                    local dist = Entity.GetAbsOrigin(enemy):Distance2D(pos)
                    local need, how = interrupt_time(ult, enemy, dist, t)
                    local by_item = key_down and enemy == state.target and has_interrupt_item(hero, dist, t)
                    if need and need + reserve <= left and not by_item then
                        Ability.CastNoTarget(ult, false, false, false, ORDER_ID)
                        state.busy_until = t + Ability.GetCastPoint(ult, true) + 0.1
                        state.fast_scan_until = t + 3.0
                        log_line(string.format("tp_split: %s, tp ends in %.2f, need %.2f + %.2f (%s), distance %d",
                            NPC.GetUnitName(enemy), left, need, reserve, how, math.floor(dist)))
                        order_done(t)
                        return true
                    elseif t - state.tps_logged > 2.0 then        -- почему не нажали — в журнал, не чаще раза в 2 с
                        state.tps_logged = t
                        log_line(string.format("tp_split: skipped %s, tp ends in %.2f, need %s (%s), distance %d%s, %.1f",
                            NPC.GetUnitName(enemy), left, need and string.format("%.2f + %.2f", need, reserve) or "-", how,
                            math.floor(dist), by_item and ", an item will do it" or "", t))
                    end
                end
            end
        end
        return false
    end
end

---Камень стоит придержать: рядом есть враг с готовым TP и здоровьем ниже порога (может сбежать).
---Пересчитывается раз в 0.3 с.
---@param hero CHero
---@param pos Vector  позиция Earth
---@param radius number
---@param t number
---@return boolean
local function should_reserve_boulder(hero, pos, radius, t)
    if not ui.sp_boulder_reserve:Get() then return false end
    if t < state.reserve_next then return state.reserve_flag end
    state.reserve_next = t + 0.3
    state.reserve_flag = false
    local limit = ui.sp_reserve_hp:Get()
    for _, enemy in pairs(Heroes.InRadius(pos, radius, Entity.GetTeamNum(hero), ENEMY, true, true)) do
        if Entity.IsAlive(enemy) and not is_spell_immune(enemy)
            and Entity.GetHealth(enemy) / math.max(Entity.GetMaxHealth(enemy), 1) * 100 <= limit
            and can_teleport(enemy) and not EX.cyclone_covers(enemy, t) then
            state.reserve_flag = true
            break
        end
    end
    return state.reserve_flag
end

---На враге есть положительный эффект, который снимает обычный диспел.
---@param enemy CHero
---@param t number
---@return boolean
local function has_dispellable_buff(enemy, t)
    -- Ghost Scepter / Ethereal: герой неуязвим к атакам
    if ui.sp_dispel_ghost:Get() and NPC.HasState(enemy, MS.MODIFIER_STATE_ATTACK_IMMUNE) then
        return true
    end
    if ui.sp_dispel_buffs:Get() then
        -- временный не-дебафф от своей же команды, у способности-источника которого SpellDispellableType = YES
        for _, modifier in pairs(NPC.GetModifiers(enemy)) do
            if not Modifier.IsDebuff(modifier) and Modifier.GetDieTime(modifier) - t > 0.7 then
                local ability = Modifier.GetAbility(modifier)
                local caster = Modifier.GetCaster(modifier)
                if ability and caster and Entity.IsSameTeam(caster, enemy)
                    and Ability.GetDispellableType(ability, false) == Enum.DispellableTypes.SPELL_DISPELLABLE_YES then
                    return true
                end
            end
        end
    end
    return false
end

---На союзнике висит вражеский дебафф, который снимает обычное развеивание (версия 1.4).
---mode 1 — только если союзник при этом в безмолвии, корнях или обезоружен; mode 2 — любой такой дебафф.
---@param ally CHero
---@param mode integer
---@param t number
---@return boolean
local function needs_dispel(ally, mode, t)
    if mode == 1 and not (NPC.IsSilenced(ally) or NPC.HasState(ally, MS.MODIFIER_STATE_ROOTED)
            or NPC.HasState(ally, MS.MODIFIER_STATE_DISARMED)) then
        return false
    end
    for _, modifier in pairs(NPC.GetModifiers(ally)) do
        if Modifier.IsDebuff(modifier) and Modifier.GetDieTime(modifier) - t > 0.7 then
            local ability = Modifier.GetAbility(modifier)
            local caster = Modifier.GetCaster(modifier)
            if ability and caster and not Entity.IsSameTeam(caster, ally)
                and Ability.GetDispellableType(ability, false) == Enum.DispellableTypes.SPELL_DISPELLABLE_YES then
                return true
            end
        end
    end
    return false
end

---Storm: Dispel Magic по союзному герою с вражеским дебаффом. true — приказ отдан.
---@param brewling Brewling
---@param hero CHero
---@param dispel CAbility
---@param t number
---@return boolean
local function dispel_ally(brewling, hero, dispel, t)
    local mode = ui.sp_dispel_ally:Get()
    local pos = Entity.GetAbsOrigin(brewling.npc)
    local range = cast_range(dispel, RANGE.dispel)
    for _, ally in pairs(Heroes.InRadius(pos, range + DISPEL_RADIUS - 100, Entity.GetTeamNum(hero), FRIEND, true, true)) do
        if ally ~= hero and Entity.IsAlive(ally) and needs_dispel(ally, mode, t) then
            local ally_pos = Entity.GetAbsOrigin(ally)
            local point = pos:Extend2D(ally_pos, math.min(pos:Distance2D(ally_pos), range))
            if EX.dispel_safe(hero, point) then          -- версия 1.16: не опускать врага, поднятого своим Cyclone
                Ability.CastPosition(dispel, point, false, false, false, ORDER_ID, true)
                brewling_cast_done(brewling, dispel, t)
                return true
            end
        end
    end
    return false
end

---Автоматические реакции брюлинга, не зависящие от цели комбо. true — приказ отдан.
---@param brewling Brewling
---@param hero CHero
---@param t number
---@return boolean
local function brewling_react(brewling, hero, t)
    local npc = brewling.npc
    if (state.unit_next[brewling.index] or 0) > t or not can_act(npc) or is_escaping(brewling) then return false end
    local pos = Entity.GetAbsOrigin(npc)

    if brewling.kind == "earth" then
        -- камень в того, кто кастует канальную способность или TP
        local channel, teleport = ui.sp_boulder_channel:Get(), ui.sp_boulder_tp:Get()
        local boulder = (channel or teleport or ui.sp_interrupt_casts:Get()) and auto_ability(npc, AB.boulder) or nil
        if boulder then
            -- версия 1.16: долгий замах сбиваем, только если камень долетит до его конца
            local victim, dist = find_interrupt_target(hero, pos, cast_range(boulder, RANGE.boulder), channel, teleport, t, nil,
                function(d) return Ability.GetCastPoint(boulder, true) + d / BOULDER_SPEED end)
            if victim and EX.boulder_allowed(victim, dist, boulder, t) then      -- под Linken's — только вслед за Cyclone
                Ability.CastTarget(boulder, victim, false, false, false, ORDER_ID)
                -- пока камень летит, другие брюлинги этого врага не сбивают
                state.interrupt_pending[Entity.GetIndex(victim)] = t + Ability.GetCastPoint(boulder, true) + dist / BOULDER_SPEED + 0.3
                brewling_cast_done(brewling, boulder, t, victim)
                return true
            end
        end
    elseif brewling.kind == "storm" then
        -- версия 1.19: Faceless Void накрыл союзника Chronosphere — раньше всего поднимаем Void в Cyclone
        if ui.sp_cyclone_chrono:Get() then
            local lift = auto_ability(npc, AB.cyclone)
            if lift and guarded("chrono", EX.chrono_save, brewling, hero, lift, pos, t) then return true end
        end
        -- Cyclone как второй способ сбить канал/TP: сюда доходим, только если Earth в этом тике камень не кинул
        local cyclone = ui.sp_cyclone_interrupt:Get() and auto_ability(npc, AB.cyclone) or nil
        if cyclone then
            local range = cast_range(cyclone, RANGE.cyclone)
            -- Версия 1.12: враг под Linken's Sphere кастует то, что сбивает камень, — Cyclone сбивает сферу (она его
            -- поглотит, поэтому правило «герой, которого бьём» тут не нужно), а каст собьёт камень, летящий следом.
            local shielded = find_interrupt_target(hero, pos, range, ui.sp_boulder_channel:Get(), ui.sp_boulder_tp:Get(), t)
            if shielded and EX.linkens_blocks(shielded) then
                if EX.pop_linkens(brewling, shielded, pos, t) then return true end
            else
                -- версия 1.16: врага ищем дальше дальности Cyclone — Storm подходит сам
                local speed = math.max(NPC.GetMoveSpeed(npc), 100)
                local victim, gap = find_interrupt_target(hero, pos, range + ui.sp_cyclone_walk:Get(), true, true, t, ui.sp_cyclone_focus:Get(),
                    function(d) return Ability.GetCastPoint(cyclone, true) + math.max(d - range, 0) / speed end)
                if victim and not EX.linkens_blocks(victim) and gap > range then
                    NPC.MoveTo(npc, pos:Extend2D(Entity.GetAbsOrigin(victim), gap - range + 60), false, false, false, false, ORDER_ID, true)
                    state.unit_next[brewling.index] = t + 0.2
                    state.unit_attack[brewling.index] = nil
                    order_done(t)
                    return true
                end
                if victim and not EX.linkens_blocks(victim) then
                    Ability.CastTarget(cyclone, victim, false, false, false, ORDER_ID)
                    state.interrupt_pending[Entity.GetIndex(victim)] = t + Ability.GetCastPoint(cyclone, true) + 0.5
                    brewling_cast_done(brewling, cyclone, t, victim)
                    return true
                end
            end
        end
        -- Dispel Magic по союзнику с вражеским дебаффом (версия 1.4) — раньше, чем по вражеским баффам
        if ui.sp_dispel_ally:Get() ~= 0 then
            local ally_dispel = auto_ability(npc, AB.dispel)
            if ally_dispel and guarded("dispel_ally", dispel_ally, brewling, hero, ally_dispel, t) then return true end
        end
        -- Dispel Magic по врагу с положительным эффектом; область 600, поэтому достаём дальше дальности каста
        local dispel = (ui.sp_dispel_ghost:Get() or ui.sp_dispel_buffs:Get()) and auto_ability(npc, AB.dispel) or nil
        if dispel then
            local range = cast_range(dispel, RANGE.dispel)
            local reach = range + DISPEL_RADIUS - 100
            for _, enemy in pairs(Heroes.InRadius(pos, reach, Entity.GetTeamNum(hero), ENEMY, true, true)) do
                if Entity.IsAlive(enemy) and not is_spell_immune(enemy) and has_dispellable_buff(enemy, t) then
                    local enemy_pos = Entity.GetAbsOrigin(enemy)
                    local point = pos:Extend2D(enemy_pos, math.min(pos:Distance2D(enemy_pos), range))
                    if EX.dispel_safe(hero, point) then
                        Ability.CastPosition(dispel, point, false, false, false, ORDER_ID, true)
                        brewling_cast_done(brewling, dispel, t)
                        return true
                    end
                end
            end
        end
        -- версия 1.11: Dispel Magic по вражеским призванным существам — после баффов и дебаффов героев
        if ui.sp_dispel_summons:Get() then
            local summon_dispel = auto_ability(npc, AB.dispel)
            if summon_dispel and guarded("dispel_summons", EX.dispel_summons, brewling, hero, summon_dispel, pos, t) then return true end
        end
    elseif brewling.kind == "fire" then
        -- версия 1.15: сейв союзника — и без клавиши, и при выключенном направлении рывка
        -- версия 1.18: но не раньше цели комбо, если рывок по настройке сначала идёт в неё
        if ui.sp_save:Get() and not EX.target_first(hero, state.target, pos, t) then
            local save_pull = auto_ability(npc, AB.pull)
            if save_pull and guarded("save_ally", EX.save_ally, brewling, hero, save_pull, pos, t) then return true end
        end
        -- версия 1.13: порвать Dream Coil союзного Puck — пока Fire Pull отмечен в «Используемых способностях»
        local pull = ui.sp_pull_coil:Get() and auto_ability(npc, AB.pull) or nil
        if pull and guarded("coil", EX.coil_pull, brewling, hero, pull, pos, t) then return true end
    end
    return false
end

---@param hero CHero
---@param t number
---@return boolean
local function react_brewlings(hero, t)
    if t < state.react_next then return false end
    state.react_next = t + 0.15
    guarded("watch_casts", EX.watch_casts, hero, t)
    -- версия 1.18: реакции разных брюлингов — в одном тике, если спам-фильтр чита пропустит ещё приказ
    local parallel, issued = ui.sp_parallel:Get(), false
    for _, brewling in ipairs(state.brewlings) do
        if issued and not (parallel and Humanizer.IsSafeToCastOrder()) then break end
        if brewling_react(brewling, hero, t) then issued = true end
    end
    return issued
end

---Точка, в сторону которой Fire тянет цель (nil — тянуть некуда).
---@param hero CHero
---@param target CHero
---@param target_pos Vector
---@param mode_override? integer  версия 1.17: взять этот режим вместо выбранного в меню
---@return Vector?
local function pull_destination(hero, target, target_pos, mode_override)
    local mode = mode_override or ui.sp_pull:Get()

    ---Прочь от остальных врагов: от их средней точки через цель.
    ---@return Vector?
    local function away()
        local sum_x, sum_y, count = 0, 0, 0
        for _, enemy in pairs(Heroes.InRadius(target_pos, 1200, Entity.GetTeamNum(hero), ENEMY, true, true)) do
            if enemy ~= target and Entity.IsAlive(enemy) then
                local p = Entity.GetAbsOrigin(enemy)
                sum_x, sum_y, count = sum_x + p.x, sum_y + p.y, count + 1
            end
        end
        if count == 0 then return nil end
        local direction = Vector(target_pos.x - sum_x / count, target_pos.y - sum_y / count, 0)
        if direction:Length2D() < 1 then return nil end
        return target_pos + direction:Normalized():Scaled(1000)
    end

    if mode == 1 then
        return EX.nearest_tower(hero, target_pos, 2500)
    elseif mode == 2 then
        return EX.nearest_ally(hero, target_pos, 2500)
    elseif mode == 3 then
        return away()
    elseif mode == 4 then
        return Input.GetWorldCursorPos()
    elseif mode == 5 then
        -- версия 1.13, «умно»: под свою башню рядом → к союзному герою рядом → прочь от остальных врагов
        -- версия 1.18: если нет ничего из этого (один враг, ни башни, ни союзника рядом) — в сторону ближайшей своей
        -- башни, то есть вглубь своей территории; раньше в такой драке Fire не тянул вовсе
        return EX.nearest_tower(hero, target_pos, 1200) or EX.nearest_ally(hero, target_pos, 1500) or away()
            or EX.nearest_tower(hero, target_pos, math.huge)
    end
    return nil
end

---Почему брюлинг пока не применяет способность по цели комбо (версия 1.18): строка в журнал при смене причины.
---@param brewling Brewling
---@param why string?  nil — причины больше нет
---@param t number
function EX.waits(brewling, why, t)
    if state.wait_why[brewling.index] == why then return end
    state.wait_why[brewling.index] = why
    if why then log_line(string.format("%s waits: %s, %.1f", brewling.kind, why, t)) end
end

---Рывок Fire сначала идёт в цель комбо, а не на спасение союзника (версия 1.18, настройка «Fire Pull: what first»):
---цель есть, её можно тянуть, есть куда, и она не дальше 900 от Fire. Иначе рывок свободен для союзника.
---@param hero CHero
---@param target CHero?
---@param pos Vector  где стоит Fire
---@param t number
---@return boolean
function EX.target_first(hero, target, pos, t)
    if ui.sp_pull_first:Get() ~= 0 or ui.sp_pull:Get() == 0 or t < state.pull_hold then return false end
    if not target or not is_valid_target(target) or is_spell_immune(target) or EX.linkens_blocks(target) then return false end
    local target_pos = Entity.GetAbsOrigin(target)
    return target_pos:Distance2D(pos) <= 900 and pull_destination(hero, target, target_pos) ~= nil
end

---Ближайший к точке живой вражеский герой в радиусе и расстояние до него.
---@param hero CHero
---@param pos Vector
---@param radius number
---@return CHero? enemy
---@return number distance
local function nearest_enemy(hero, pos, radius)
    local best, best_dist = nil, math.huge
    for _, enemy in pairs(Heroes.InRadius(pos, radius, Entity.GetTeamNum(hero), ENEMY, true, true)) do
        if Entity.IsAlive(enemy) then
            local dist = Entity.GetAbsOrigin(enemy):Distance2D(pos)
            if dist < best_dist then best, best_dist = enemy, dist end
        end
    end
    return best, best_dist
end

---Точка на distance дальше от угрозы по прямой «угроза → юнит».
---@param pos Vector
---@param threat_pos Vector
---@param distance number
---@return Vector
local function step_away(pos, threat_pos, distance)
    local away = Vector(pos.x - threat_pos.x, pos.y - threat_pos.y, 0)
    if away:Length2D() < 1 then away = Vector(1, 0, 0) end
    return pos + away:Normalized():Scaled(distance)
end

---Приказ движения брюлингу с паузой перед следующим приказом этому же юниту.
---@param brewling Brewling
---@param destination Vector
---@param pause number
---@param t number
local function brewling_move(brewling, destination, pause, t)
    NPC.MoveTo(brewling.npc, destination, false, false, false, false, ORDER_ID, true)
    state.unit_next[brewling.index] = t + pause
    state.unit_attack[brewling.index] = nil      -- после манёвра приказ атаки надо отдать заново
    state.act = brewling.kind .. ": move"
    order_done(t)
end

---По кому отдать приказ атаки, чтобы вражеская башня сменила цель (переагр), — или nil, если принять её
---выстрелы некому. Принять могут Earth и союзные линейные крипы, стоящие в радиусе атаки башни.
---«Кликаем» по ближайшему к брюлингу союзному линейному крипу, а если крипов рядом нет — по Earth.
---@param hero CHero
---@param npc CNPC         брюлинг, по которому стреляет башня
---@param tower_pos Vector
---@param reach number     дальность атаки башни вместе с её хуллом
---@return CNPC?
local function aggro_decoy(hero, npc, tower_pos, reach)
    local pos = Entity.GetAbsOrigin(npc)
    local has_taker = false
    ---@type CNPC?
    local click, click_dist = nil, math.huge
    for _, unit in pairs(NPCs.InRadius(tower_pos, reach + 300, Entity.GetTeamNum(hero), FRIEND, false, true)) do
        if unit ~= npc and Entity.IsAlive(unit) and NPC.IsLaneCreep(unit) then
            local unit_pos = Entity.GetAbsOrigin(unit)
            if unit_pos:Distance2D(tower_pos) <= reach + NPC.GetHullRadius(unit) then has_taker = true end
            local dist = unit_pos:Distance2D(pos)
            if dist < click_dist then click, click_dist = unit, dist end
        end
    end
    for _, other in ipairs(state.brewlings) do
        if other.kind == "earth" and other.npc ~= npc and Entity.IsAlive(other.npc)
            and Entity.GetAbsOrigin(other.npc):Distance2D(tower_pos) <= reach + NPC.GetHullRadius(other.npc) then
            has_taker = true
            click = click or other.npc
        end
    end
    return has_taker and click or nil
end

---Вражеская башня стреляет по хрупкому брюлингу (Storm, Fire, Void): переагр на Earth или крипов либо выход
---из радиуса — по настройке «Enemy tower». Earth не трогаем: он принимает выстрелы.
---[допущение] Переагр — игровая механика, которой нет ни в доке API, ни в данных игры: башня выбирает цель
---заново, когда её текущая цель получает приказ атаки по союзному юниту. Новую цель башня выбирает сама,
---поэтому приказ отдаётся, только если в её радиусе есть Earth или союзные линейные крипы. Сработает ли приказ
---по Earth (а не по крипу), неизвестно. Два приказа подряд не помогли — 5 с не повторяем (режим 1) или выходим
---из радиуса (режим 2). В игре не проверено.
---@param brewling Brewling
---@param hero CHero
---@param player CPlayer
---@param pos Vector  позиция брюлинга
---@param t number
---@return boolean issued
local function tower_micro(brewling, hero, player, pos, t)
    local mode = ui.mc_tower:Get()
    if mode == 0 or brewling.kind == "earth" then return false end
    local npc, index = brewling.npc, brewling.index
    for _, tower in pairs(Towers.InRadius(pos, 1100, Entity.GetTeamNum(hero), ENEMY)) do
        if Entity.IsAlive(tower) and Tower.GetAttackTarget(tower) == npc then
            local tower_pos = Entity.GetAbsOrigin(tower)
            local reach = NPC.GetAttackRange(tower) + NPC.GetAttackRangeBonus(tower) + NPC.GetHullRadius(tower)
            if mode ~= 3 then
                if t < (state.unit_aggro[index] or 0) then return false end   -- приказ отдан: ждём, пока башня сменит цель
                local tries = state.unit_aggro_tries[index] or 0
                local decoy = tries < 2 and aggro_decoy(hero, npc, tower_pos, reach) or nil
                if decoy then
                    Player.AttackTarget(player, npc, decoy, false, false, false, ORDER_ID, true)
                    state.unit_aggro[index] = t + 1.0
                    state.unit_aggro_tries[index] = tries + 1
                    state.unit_next[index] = t + 0.15
                    state.unit_attack[index] = nil       -- следующим приказом брюлинг возвращается к настоящей цели
                    order_done(t)
                    return true
                end
                if mode == 1 then
                    if tries >= 2 then
                        state.unit_aggro[index] = t + 5.0
                        state.unit_aggro_tries[index] = nil
                    end
                    return false
                end
            end
            local step = math.max(reach + NPC.GetHullRadius(npc) - pos:Distance2D(tower_pos), 0) + 200
            brewling_move(brewling, step_away(pos, tower_pos, step), 0.6, t)
            state.unit_aggro_tries[index] = nil
            return true
        end
    end
    state.unit_aggro_tries[index] = nil                  -- башня по этому брюлингу не стреляет
    return false
end

---Микроконтроль одного брюлинга: отход при малом HP, вражеская башня, дистанция Storm.
---Здоровье проверяется каждый раз (иначе раненый брюлинг успел бы ударить и выйти из Wind Walk),
---башня и дистанция Storm — 5 раз в секунду на брюлинга.
---@param brewling Brewling
---@param hero CHero
---@param player CPlayer
---@param t number
---@return boolean issued  отдан приказ
---@return boolean hold    приказа нет, но брюлинг в этом тике не атакует (отступил и ждёт)
local function brewling_micro(brewling, hero, player, t)
    local index = brewling.index
    local npc = brewling.npc
    local pos = Entity.GetAbsOrigin(npc)

    -- 1. мало здоровья: не атакуем и отходим от ближайшего врага; Storm сначала уходит в Wind Walk
    local limit = ui.mc_retreat_hp:Get()
    if limit > 0 and Entity.GetHealth(npc) / math.max(Entity.GetMaxHealth(npc), 1) * 100 <= limit then
        local threat = nearest_enemy(hero, pos, 900)
        if not threat then
            return false, true                   -- врагов рядом нет: стоим на месте и не атакуем
        end
        if brewling.kind == "storm" and ui.mc_retreat_ww:Get() then
            local wind_walk = auto_ability(npc, AB.wind_walk)
            if wind_walk then
                Ability.CastNoTarget(wind_walk, false, false, false, ORDER_ID)
                state.unit_next[index] = t + 0.1
                order_done(t)
                return true, false
            end
        end
        brewling_move(brewling, step_away(pos, Entity.GetAbsOrigin(threat), 500), 0.5, t)
        return true, false
    end

    if t < (state.unit_micro[index] or 0) then return false, false end
    state.unit_micro[index] = t + 0.2

    -- 2. вражеская башня стреляет по хрупкому брюлингу — переагр на Earth / крипов или выход из радиуса
    if tower_micro(brewling, hero, player, pos, t) then return true, false end

    -- 3. Storm (дальний бой) держит дистанцию: шаг назад не чаще раза в 0.9 с, между шагами атакует
    -- (версия 1.14: пока готовится удар из Wind Walk, Storm невидим и не отходит — шаг назад сорвал бы атаку)
    if brewling.kind == "storm" and ui.mc_storm_kite:Get() and t - (state.unit_kite[index] or 0) > 0.9
        and not state.wind_walk[index] then
        local keep = ui.mc_storm_dist:Get()
        local threat, dist = nearest_enemy(hero, pos, keep)
        if threat then
            state.unit_kite[index] = t
            brewling_move(brewling, step_away(pos, Entity.GetAbsOrigin(threat), keep - dist + 150), 0.35, t)
            return true, false
        end
    end
    return false, false
end

---Один приказ одному брюлингу. true — приказ отдан.
---@param brewling Brewling
---@param hero CHero
---@param player CPlayer
---@param target CHero
---@param t number
---@return boolean
local function brewling_act(brewling, hero, player, target, t)
    local npc = brewling.npc
    if (state.unit_next[brewling.index] or 0) > t or not can_act(npc) or is_escaping(brewling) then return false end
    -- версия 1.19: Storm идёт поднимать Void из купола — ни микроконтроль, ни комбо его не разворачивают
    if brewling.kind == "storm" and t < state.storm_busy_until then return false end

    local issued, hold = brewling_micro(brewling, hero, player, t)
    if issued then return true end
    if hold then return false end

    local pos = Entity.GetAbsOrigin(npc)
    local target_pos = Entity.GetAbsOrigin(target)
    local dist = pos:Distance2D(target_pos)
    local immune = is_spell_immune(target)

    if brewling.kind == "earth" then
        -- версия 1.18: замах камня уже идёт — никаким новым приказом его не сбиваем. Спрашиваем у самой способности:
        -- считает ли IsCastable способность готовой во время её же замаха, дока не говорит
        local hurl = NPC.GetAbility(npc, AB.boulder)
        if hurl and Ability.IsInAbilityPhase(hurl) then return false end
        local boulder = ui.sp_boulder_stun:Get() and auto_ability(npc, AB.boulder) or nil
        if boulder then
            -- Версия 1.18: бросок приказывается и чуть издалека — Earth сам доходит до дальности и бросает сразу
            -- (раньше он шёл приказом атаки, а камень ждал следующего тика уже в дальности). Причина, по которой
            -- камень не летит, пишется в журнал.
            local range = cast_range(boulder, RANGE.boulder)
            ---@type string?
            local why = nil
            if immune then
                why = "boulder: the target is spell immune"
            elseif is_disabled(target) then
                why = "boulder: the target is already disabled"
            elseif dist > range + ui.sp_boulder_walk:Get() then
                why = "boulder: the target is out of reach"
            elseif not EX.boulder_allowed(target, dist, boulder, t) then
                why = "boulder: Linken's Sphere"
            elseif should_reserve_boulder(hero, pos, range + 200, t) then
                why = "boulder: kept for an enemy TP"
            end
            EX.waits(brewling, why, t)
            if not why then
                Ability.CastTarget(boulder, target, false, false, false, ORDER_ID)
                brewling_cast_done(brewling, boulder, t, target)
                return true
            end
        end
    elseif brewling.kind == "storm" then
        -- Версия 1.14: удар из Wind Walk. После каста невидимость наступает через fade_time — до этого Storm не
        -- атакует (невидимость спала бы без прибавки урона), а подходит, если цель дальше дальности атаки; затем —
        -- приказ атаки. Пока удар не нанесён, остальное в комбо Storm не применяет.
        local strike = state.wind_walk[brewling.index]
        if strike then
            if t >= strike.give_up
                or (strike.ordered and t >= strike.ordered + 0.3 and not NPC.HasState(npc, MS.MODIFIER_STATE_INVISIBLE)) then
                state.wind_walk[brewling.index] = nil       -- удар нанесён (невидимость спала) либо не сложилось
            elseif t < strike.attack_at then
                local reach = NPC.GetAttackRange(npc) + NPC.GetAttackRangeBonus(npc) + NPC.GetHullRadius(npc) + NPC.GetHullRadius(target)
                if dist > reach and not strike.moved then
                    strike.moved = true
                    brewling_move(brewling, pos:Extend2D(target_pos, dist - reach + 50), 0.1, t)
                    return true
                end
                return false
            elseif not strike.ordered then
                Player.AttackTarget(player, npc, target, false, false, false, ORDER_ID, true)
                strike.ordered = t
                state.unit_attack[brewling.index] = { index = Entity.GetIndex(target), time = t }
                state.attacked_recent[Entity.GetIndex(target)] = t
                order_done(t)
                return true
            elseif not state.unit_attack[brewling.index] then
                -- манёвр (например, уход из-под башни) сбил приказ атаки — отдаём его заново
                Player.AttackTarget(player, npc, target, false, false, false, ORDER_ID, true)
                strike.ordered = t
                state.unit_attack[brewling.index] = { index = Entity.GetIndex(target), time = t }
                order_done(t)
                return true
            else
                return false                                 -- приказ атаки отдан: ждём удара
            end
        end
        -- версия 1.12: цель под Linken's Sphere — Cyclone сбивает сферу, следом летит камень Earth
        -- (если камень бережётся под чужой TP, Earth его не бросит — тогда и Cyclone на сферу не тратим)
        if ui.sp_boulder_stun:Get() and not is_disabled(target)
            and not should_reserve_boulder(hero, pos, RANGE.boulder + 200, t)
            and EX.pop_linkens(brewling, target, pos, t) then
            return true
        end
        local mode = ui.sp_cyclone:Get()
        local cyclone = mode ~= 0 and auto_ability(npc, AB.cyclone) or nil
        if cyclone then
            local range = cast_range(cyclone, RANGE.cyclone)
            ---@type CHero?
            local victim = nil
            if mode == 1 then
                -- версия 1.16: другой враг — ближайший к цели комбо; если он вне дальности, Storm подходит
                victim = find_secondary(hero, pos, target, range + ui.sp_cyclone_walk:Get(), t, target_pos)
                if victim then
                    local victim_pos = Entity.GetAbsOrigin(victim)
                    local gap = pos:Distance2D(victim_pos) - range
                    if gap > 0 then
                        brewling_move(brewling, pos:Extend2D(victim_pos, gap + 60), 0.2, t)
                        return true
                    end
                end
            elseif not immune and not is_disabled(target) and dist <= range and not EX.linkens_blocks(target) then
                victim = target
            end
            if victim then
                Ability.CastTarget(cyclone, victim, false, false, false, ORDER_ID)
                brewling_cast_done(brewling, cyclone, t, victim)
                return true
            end
        end
        local ww_mode = ui.sp_wind_walk:Get()
        local wind_walk = ww_mode ~= 0 and auto_ability(npc, AB.wind_walk) or nil
        if wind_walk then
            local attack_range = NPC.GetAttackRange(npc)
            if ww_mode == 1 then
                -- догнать далёкую цель (как было до 1.14)
                if dist > attack_range + 150 then
                    Ability.CastNoTarget(wind_walk, false, false, false, ORDER_ID)
                    brewling_cast_done(brewling, wind_walk, t)
                    return true
                end
            elseif dist <= attack_range + 400 and not NPC.HasState(target, MS.MODIFIER_STATE_ATTACK_IMMUNE)
                and not NPC.HasState(npc, MS.MODIFIER_STATE_INVISIBLE) then
                -- удар из невидимости: каст, затем (см. начало ветки) пауза на fade_time и приказ атаки
                Ability.CastNoTarget(wind_walk, false, false, false, ORDER_ID)
                state.wind_walk[brewling.index] = { attack_at = t + SPLIT.ww_fade + 0.1, give_up = t + 4.0 }
                brewling_cast_done(brewling, wind_walk, t)
                return true
            end
        end
    elseif brewling.kind == "fire" then
        -- Fire Pull: тянет цель в выбранную сторону. Не пробивает иммунитет к магии (ENEMIES_NO).
        -- версия 1.18: замах рывка уже идёт — никаким новым приказом его не сбиваем (как у камня Earth)
        local own_pull = NPC.GetAbility(npc, AB.pull)
        if own_pull and Ability.IsInAbilityPhase(own_pull) then return false end
        local pull = auto_ability(npc, AB.pull)       -- версия 1.17: переключатель — пункт Fire Pull в «Используемых способностях»
        -- версия 1.18: по настройке рывок сначала идёт в цель комбо; союзника Fire спасает, когда тянуть её нельзя
        local first = pull ~= nil and EX.target_first(hero, target, pos, t)
        -- версия 1.15: сейв союзника (работает и при выключенном направлении рывка)
        if pull and not first and ui.sp_save:Get() and guarded("save_ally", EX.save_ally, brewling, hero, pull, pos, t) then return true end
        -- версия 1.13: сначала — порвать Dream Coil союзного Puck (любому врагу на привязи рядом, не только цели)
        if pull and ui.sp_pull_coil:Get() and guarded("coil", EX.coil_pull, brewling, hero, pull, pos, t) then return true end
        if pull and ui.sp_pull:Get() ~= 0 and t >= state.pull_hold then
            -- Версия 1.18: рывок приказывается издалека (Fire сам добегает на 150 и тянет) и повторяется с новой
            -- точкой направления, пока каста нет; приказ атаки в это время Fire не получает. Раньше приказ шёл
            -- только вплотную, а через 0.6 с его мог перебить приказ атаки.
            local edge_dist = dist - NPC.GetHullRadius(npc) - NPC.GetHullRadius(target)
            ---@type string?, Vector?
            local why, destination = nil, nil
            if immune then
                why = "pull: the target is spell immune"
            elseif EX.linkens_blocks(target) then
                why = "pull: Linken's Sphere"
            elseif edge_dist > cast_range(pull, RANGE.pull) + 50 + ui.sp_pull_walk:Get() then
                why = "pull: the target is out of reach"
            else
                destination = pull_destination(hero, target, target_pos)
                if not destination then why = "pull: no direction for mode " .. ui.sp_pull:Get() end
            end
            EX.waits(brewling, why, t)
            if destination then
                -- приказы идут, а каста нет дольше 3 с: 2 с Fire просто бьёт цель, потом пробуем снова
                local watch = state.pull_watch
                if watch and not watch.cast and watch.victim == target and t - watch.ordered < 1.5 and t - watch.first > 3.0 then
                    log_line(string.format("fire_pull: %d order(s) in %.1f s gave no cast, Fire attacks for 2 s, %.1f", watch.count, t - watch.first, t))
                    state.pull_watch, state.pull_hold = nil, t + 2.0
                else
                    local length = PULL_DISTANCE[Ability.GetLevel(pull)] or PULL_DISTANCE[#PULL_DISTANCE]
                    return EX.fire_pull(brewling, pull, target, target_pos:Extend2D(destination, length),
                        "direction mode " .. ui.sp_pull:Get(), t)
                end
            end
        end
    elseif brewling.kind == "void" then
        local pulse = auto_ability(npc, AB.pulse)
        if pulse and not immune and dist <= RANGE.pulse - 50 then
            Ability.CastNoTarget(pulse, false, false, false, ORDER_ID)
            brewling_cast_done(brewling, pulse, t)
            return true
        end
    end

    -- Атака цели: при смене цели; если брюлинг перестал бить — не чаще раза в секунду; и раз в 2.5 с для страховки.
    local target_index = Entity.GetIndex(target)
    local last = state.unit_attack[brewling.index]
    local since = last and t - last.time or math.huge
    if not last or last.index ~= target_index or since > 2.5 or (since > 1.0 and not NPC.IsAttacking(npc)) then
        Player.AttackTarget(player, npc, target, false, false, false, ORDER_ID, true)
        state.unit_attack[brewling.index] = { index = target_index, time = t }
        state.attacked_recent[target_index] = t
        state.act = brewling.kind .. ": attack " .. NPC.GetUnitName(target)
        order_done(t)
        return true
    end
    return false
end

---@param hero CHero
---@param player CPlayer
---@param target CHero
---@param t number
---@return boolean
local function control_brewlings(hero, player, target, t)
    -- Версия 1.18: приказ получает каждый брюлинг, которому есть что делать, в одном тике — камень, рывок и Cyclone
    -- уходят вместе (раньше — один приказ на всех за «Паузу между приказами»). Следующий приказ в том же тике
    -- отдаётся, только пока спам-фильтр чита его пропустит.
    local parallel, issued = ui.sp_parallel:Get(), false
    for _, brewling in ipairs(state.brewlings) do
        if issued and not (parallel and Humanizer.IsSafeToCastOrder()) then break end
        if brewling_act(brewling, hero, player, target, t) then issued = true end
    end
    return issued
end

---Модуль побега (версия 1.4): отмеченные брюлинги уходят от ближайшего вражеского героя. Storm сначала уходит в
---Wind Walk, Earth оглушает камнем подошедшего вплотную. Врагов в 1600 нет — брюлинг стоит. true — приказ отдан.
---@param hero CHero
---@param t number
---@return boolean
local function escape_brewlings(hero, t)
    -- Версия 1.16: главный брюлинг — тот, на чьём месте герой появится после Primal Split: Earth, без него — Storm,
    -- затем Fire ([допущение]: порядок со слов пользователя, в данных игры его нет). Остальные его прикрывают.
    ---@type Brewling?
    local carrier = nil
    for _, kind in ipairs({ "earth", "storm", "fire" }) do
        for _, brewling in ipairs(state.brewlings) do
            if not carrier and brewling.kind == kind and Entity.IsAlive(brewling.npc) then carrier = brewling end
        end
    end
    local carrier_pos = carrier and Entity.GetAbsOrigin(carrier.npc) or nil
    ---@type CHero?
    local chaser = nil
    if carrier_pos and ui.esc_cover:Get() then chaser = nearest_enemy(hero, carrier_pos, 700) end

    for _, brewling in ipairs(state.brewlings) do
        local npc = brewling.npc
        if is_escaping(brewling) and (state.unit_next[brewling.index] or 0) <= t and can_act(npc) then
            local pos = Entity.GetAbsOrigin(npc)
            -- прикрытие главного: рядом с ним вражеский герой
            if chaser and carrier and carrier_pos and brewling ~= carrier then
                local chaser_pos = Entity.GetAbsOrigin(chaser)
                if brewling.kind == "storm" and not is_spell_immune(chaser) and not is_disabled(chaser)
                    and not EX.linkens_blocks(chaser) then
                    -- Storm поднимает преследователя в Cyclone, подходя на дальность
                    local cyclone = auto_ability(npc, AB.cyclone)
                    if cyclone then
                        local gap = pos:Distance2D(chaser_pos) - cast_range(cyclone, RANGE.cyclone)
                        if gap <= 0 then
                            Ability.CastTarget(cyclone, chaser, false, false, false, ORDER_ID)
                            brewling_cast_done(brewling, cyclone, t)
                            return true
                        elseif gap <= 400 then
                            brewling_move(brewling, pos:Extend2D(chaser_pos, gap + 60), 0.2, t)
                            return true
                        end
                    end
                elseif brewling.kind == "fire" then
                    local pull = auto_ability(npc, AB.pull)
                    if pull then
                        local reach = cast_range(pull, RANGE.pull) + 50
                        local length = PULL_DISTANCE[Ability.GetLevel(pull)] or PULL_DISTANCE[#PULL_DISTANCE]
                        local hull = NPC.GetHullRadius(npc)
                        if pos:Distance2D(carrier_pos) - hull - NPC.GetHullRadius(carrier.npc) <= reach then
                            -- Fire рядом с главным: уносит его рывком (Fire уезжает вместе с ним)
                            local point = EX.escape_point(hero, carrier_pos, chaser_pos, length) or step_away(carrier_pos, chaser_pos, length)
                            ---@type any
                            local carried = carrier.npc
                            return EX.fire_pull(brewling, pull, carried, point, "escape, carry " .. carrier.kind, t)
                        elseif pos:Distance2D(chaser_pos) - hull - NPC.GetHullRadius(chaser) <= reach
                            and not is_spell_immune(chaser) and not EX.linkens_blocks(chaser) then
                            -- Fire рядом с преследователем: оттаскивает его от главного
                            return EX.fire_pull(brewling, pull, chaser, step_away(chaser_pos, carrier_pos, length),
                                "escape, drag the chaser off", t)
                        end
                    end
                end
            end
            local threat, dist = nearest_enemy(hero, pos, 1600)
            if threat then
                if brewling.kind == "storm" and ui.mc_retreat_ww:Get()
                    and not NPC.HasState(npc, MS.MODIFIER_STATE_INVISIBLE) then
                    local wind_walk = auto_ability(npc, AB.wind_walk)
                    if wind_walk then
                        Ability.CastNoTarget(wind_walk, false, false, false, ORDER_ID)
                        state.unit_next[brewling.index] = t + 0.1
                        order_done(t)
                        return true
                    end
                end
                if brewling.kind == "earth" and ui.esc_boulder:Get() and dist <= 500
                    and not is_spell_immune(threat) and not is_disabled(threat) then
                    local boulder = auto_ability(npc, AB.boulder)
                    if boulder then
                        Ability.CastTarget(boulder, threat, false, false, false, ORDER_ID)
                        brewling_cast_done(brewling, boulder, t)
                        return true
                    end
                end
                -- версия 1.16: путь без деревьев и непроходимых мест, по возможности к своей башне; если все
                -- направления перекрыты — как раньше, прямо от врага
                local threat_pos = Entity.GetAbsOrigin(threat)
                brewling_move(brewling, EX.escape_point(hero, pos, threat_pos, 700) or step_away(pos, threat_pos, 700), 0.4, t)
                return true
            end
        end
    end
    return false
end

---Fire Pull по клавише (версия 1.17). Цель — ближайший к курсору герой, вражеский или союзный (не дальше 600 от
---курсора; свой герой и брюлинги не в счёт), иначе текущая цель скрипта. Врага тянет в сторону из списка «Fire: Pull
---target» («Выкл» — как «Умно»), союзника — под свою башню рядом, иначе прочь от врагов. Направление не нашлось —
---к ближайшей своей башне, без неё — к курсору, а если курсор стоит на самой цели — от Fire. Приказ отдаётся и
---издалека (до 1200): к цели Fire подходит сам, как при обычном касте. true — приказ отдан.
---@param brewling Brewling
---@param hero CHero
---@param pull CAbility
---@param t number
---@return boolean
function EX.manual_pull(brewling, hero, pull, t)
    local team, cursor = Entity.GetTeamNum(hero), Input.GetWorldCursorPos()
    ---@type CHero?
    local victim, best = nil, math.huge
    for _, side in ipairs({ ENEMY, FRIEND }) do
        for _, candidate in pairs(Heroes.InRadius(cursor, 600, team, side, true, true)) do
            if candidate ~= hero and Entity.IsAlive(candidate) and not is_brewling_name(NPC.GetUnitName(candidate)) then
                local dist = Entity.GetAbsOrigin(candidate):Distance2D(cursor)
                if dist < best then victim, best = candidate, dist end
            end
        end
    end
    victim = victim or state.target
    if not victim or not is_valid_target(victim) or is_spell_immune(victim) then return false end
    local pos, fire_pos = Entity.GetAbsOrigin(victim), Entity.GetAbsOrigin(brewling.npc)
    if pos:Distance2D(fire_pos) > 1200 then return false end
    ---@type Vector?
    local destination
    if Entity.IsSameTeam(victim, hero) then
        destination = EX.nearest_tower(hero, pos, 1200) or pull_destination(hero, victim, pos, 3)
    else
        local mode = ui.sp_pull:Get()
        destination = pull_destination(hero, victim, pos, mode ~= 0 and mode or 5)
    end
    -- точка должна задавать направление: ближе 50 к цели — не годится
    if not destination or destination:Distance2D(pos) < 50 then destination = EX.nearest_tower(hero, pos, 6000) end
    if not destination or destination:Distance2D(pos) < 50 then destination = cursor end
    if destination:Distance2D(pos) < 50 then destination = fire_pos:Extend2D(pos, fire_pos:Distance2D(pos) + 500) end
    local length = PULL_DISTANCE[Ability.GetLevel(pull)] or PULL_DISTANCE[#PULL_DISTANCE]
    return EX.fire_pull(brewling, pull, victim, pos:Extend2D(destination, length), "key", t)
end

-- Клавиши способностей брюлингов (версия 1.4): имя бинда в ui -> кто и что применяет
---@type table<string, {unit: string, ability: string, mode: "target"|"point"|"notarget"|"pull"}>
local MANUAL = {
    key_pull = { unit = "fire", ability = AB.pull, mode = "pull" },       -- версия 1.17
    key_boulder = { unit = "earth", ability = AB.boulder, mode = "target" },
    key_dispel = { unit = "storm", ability = AB.dispel, mode = "point" },
    key_cyclone = { unit = "storm", ability = AB.cyclone, mode = "target" },
    key_wind_walk = { unit = "storm", ability = AB.wind_walk, mode = "notarget" },
}

---Опрашивает клавиши версии 1.4: переключатель режима побега и клавиши способностей брюлингов.
---Нажатие способности запоминается на 0.6 с — приказ уйдёт, как только это разрешит пауза между приказами.
---@param t number
local function poll_keys(t)
    if ui.esc_enabled:Get() then
        if key_pressed("esc_key") then state.escape_on = not state.escape_on end
    else
        state.escape_on = false
    end
    for name in pairs(MANUAL) do
        if key_pressed(name) then state.manual[name] = t + 0.6 end
    end
    -- версия 1.11: клавиша включает и выключает авто-стойку; 2 секунды новое состояние видно на экране
    if key_pressed("st_toggle_key") then
        flip(TOGGLE_BY_ABILITY[AB.brawler], "key")
        state.stance_notice = t + 2.0
    end
end

---Выполняет запомненные нажатия клавиш способностей брюлингов. true — приказ отдан.
---Цель направленных способностей — вражеский герой у курсора (не дальше 600), иначе текущая цель скрипта.
---@param hero CHero
---@param t number
---@return boolean
local function manual_cast(hero, t)
    for name, deadline in pairs(state.manual) do
        if t > deadline then
            state.manual[name] = nil
        else
            local def = MANUAL[name]
            ---@type Brewling?
            local caster = nil
            for _, brewling in ipairs(state.brewlings) do
                if brewling.kind == def.unit then
                    caster = brewling
                    break
                end
            end
            -- ждём, пока брюлинг закончит предыдущий каст (unit_next), иначе новый приказ сбил бы его анимацию
            local ability = caster and (state.unit_next[caster.index] or 0) <= t and can_act(caster.npc)
                and ready_ability(caster.npc, def.ability) or nil
            if caster and ability and def.mode == "pull" then
                -- Fire Pull сам ведёт свои паузы и журнал (EX.fire_pull); некого тянуть — нажатие ждёт до срока
                if EX.manual_pull(caster, hero, ability, t) then
                    state.manual[name] = nil
                    return true
                end
            elseif caster and ability then
                local done = false
                if def.mode == "target" then
                    ---@type CHero?
                    local victim = Input.GetNearestHeroToCursor(Entity.GetTeamNum(hero), ENEMY)
                    if not victim or Entity.GetAbsOrigin(victim):Distance2D(Input.GetWorldCursorPos()) > 600 then
                        victim = state.target
                    end
                    if victim and is_valid_target(victim) and not is_spell_immune(victim) then
                        Ability.CastTarget(ability, victim, false, false, false, ORDER_ID)
                        done = true
                    end
                elseif def.mode == "point" then
                    Ability.CastPosition(ability, Input.GetWorldCursorPos(), false, false, false, ORDER_ID, true)
                    done = true
                else
                    Ability.CastNoTarget(ability, false, false, false, ORDER_ID)
                    done = true
                end
                if done then
                    brewling_cast_done(caster, ability, t)
                    state.manual[name] = nil
                    return true
                end
            end
        end
    end
    return false
end

--#endregion

--#region Авто-стойки ---------------------------------------------------------------------------

---Нужно ли реагировать на способность с таким типом урона (переключатели «React: ...»).
---@param ability CAbility?
---@return boolean
local function reacts_to(ability)
    if not ability then return ui.st_react_notype:Get() end
    local damage_type = Ability.GetDamageType(ability)   -- Enum.DamageTypes, битовая маска
    if damage_type & DMG.DAMAGE_TYPE_MAGICAL ~= 0 and ui.st_react_magical:Get() then return true end
    if damage_type & DMG.DAMAGE_TYPE_PHYSICAL ~= 0 and ui.st_react_physical:Get() then return true end
    if damage_type & DMG.DAMAGE_TYPE_PURE ~= 0 and ui.st_react_pure:Get() then return true end
    if damage_type == DMG.DAMAGE_TYPE_NONE then return ui.st_react_notype:Get() end
    return false
end

---По герою применили способность: держим «режим способности» заданное в меню время.
---@param t number
local function mark_spell(t)
    state.spell_until = math.max(state.spell_until, t + ui.st_spell_hold:Get())
end

---Шанс (в процентах), что атака юнита пробьёт уклонение, по предметам в его активных слотах.
---Внутри группы берётся наибольший шанс; группы — независимые события: 1 - (1 - a)(1 - b).
---@param npc CNPC
---@return number
local function pierce_chance(npc)
    local best = { pierce = 0, lightning = 0 }
    for _, def in ipairs(PIERCE_ITEMS) do
        if def.chance > best[def.group] and ui.st_pierce_items:Get(def.label) and NPC.HasItem(npc, def.name, true) then
            best[def.group] = def.chance
        end
    end
    return (1 - (1 - best.pierce / 100) * (1 - best.lightning / 100)) * 100
end

---Модификатор — эффект Bloodthorn: дебафф, источник которого — предмет item_bloodthorn.
---@param modifier CModifier
---@return boolean
local function is_bloodthorn_debuff(modifier)
    if not Modifier.IsDebuff(modifier) then return false end
    local ability = Modifier.GetAbility(modifier)
    if ability then
        return Ability.GetName(ability) == BLOODTHORN_ITEM
    end
    -- предмета нет в списке способностей чита — запасной признак по имени модификатора (только поиск)
    return Modifier.GetName(modifier):find("bloodthorn", 1, true) ~= nil
end

---На герое висит активный эффект Bloodthorn.
---@param hero CHero
---@return boolean
local function under_bloodthorn(hero)
    for _, modifier in pairs(NPC.GetModifiers(hero)) do
        if is_bloodthorn_debuff(modifier) then return true end
    end
    return false
end

---Героя атакуют. attacker — кто именно (если известен): по его предметам выбирается стойка в дуэли.
---@param t number
---@param attacker? CNPC
local function mark_attacked(t, attacker)
    state.attacked_until = math.max(state.attacked_until, t + 1.5)
    if attacker and ui.st_both:Get() == 2 then
        local chance = pierce_chance(attacker)
        -- запоминаем самого «точного» из недавно атаковавших
        if chance >= state.pierce_chance or t >= state.pierce_until then
            state.pierce_chance, state.pierce_until = chance, t + 1.5
        end
    end
end

---10 раз в секунду опрашивает врагов рядом: кто атакует героя и кто кастует в него способность.
---@param hero CHero
---@param t number
local function scan_threats(hero, t)
    if NPC.IsAttacking(hero) then
        -- между ударами IsAttacking гаснет (в игре он true только на замахе), поэтому срок держит HR.attacking:
        -- настройка из меню, но не меньше цикла атаки (версия 1.18; раньше — ровно секунда)
        HR.attacking(hero, t)
    end
    if t < state.threat_next then return end
    state.threat_next = t + 0.05     -- версия 1.11: 20 раз в секунду (было 10)

    -- Bloodthorn: начало эффекта ловит OnModifierCreate, здесь — редкий опрос (2.5 раза в секунду),
    -- который продлевает флаг, пока эффект висит, и даёт ему погаснуть, когда эффект снят.
    if t >= state.bloodthorn_next and ui.st_bloodthorn:Get() ~= 0 then
        state.bloodthorn_next = t + 0.4
        if under_bloodthorn(hero) then
            state.bloodthorn_until = t + 0.5
        end
    end

    local pos = Entity.GetAbsOrigin(hero)
    local team = Entity.GetTeamNum(hero)
    local my_hull = NPC.GetHullRadius(hero)
    for _, enemy in pairs(Heroes.InRadius(pos, 1500, team, ENEMY, false, true)) do   -- иллюзии тоже бьют
        if Entity.IsAlive(enemy) then
            local dist = Entity.GetAbsOrigin(enemy):Distance2D(pos)
            local facing = NPC.GetTimeToFacePosition(enemy, pos) <= 0.15             -- враг повёрнут к герою
            if facing and NPC.IsAttacking(enemy) then
                local reach = NPC.GetAttackRange(enemy) + NPC.GetAttackRangeBonus(enemy) + my_hull + NPC.GetHullRadius(enemy) + 150
                if dist <= reach then mark_attacked(t, enemy) end
            end
            if not NPC.IsIllusion(enemy) then
                for i = 0, 9 do
                    local ability = NPC.GetAbilityByIndex(enemy, i)
                    if ability and Ability.IsInAbilityPhase(ability) and reacts_to(ability) then
                        local range = Ability.GetCastRange(ability)
                        -- способность без дальности (вокруг себя) — по дистанции; с дальностью — ещё и по повороту
                        if (range <= 0 and dist <= 700) or (range > 0 and facing and dist <= range + 300) then
                            mark_spell(t)
                        end
                    end
                end
            end
        end
    end
    for _, tower in pairs(Towers.InRadius(pos, 1100, team, ENEMY)) do
        if Entity.IsAlive(tower) and Tower.GetAttackTarget(tower) == hero then
            mark_attacked(t)
        end
    end
end

---Герой читает свиток телепорта (версия 1.4). Сапоги телепорта в данных игры пассивные — канал идёт у свитка.
---Опрос 10 раз в секунду.
---@param hero CHero
---@param t number
---@return boolean
local function is_teleporting(hero, t)
    if t >= state.tp_next then
        state.tp_next = t + 0.1
        local tp = NPC.GetItem(hero, TP_ITEM, false)     -- isReal = false: свиток лежит в отдельном слоте
        state.tp_flag = tp ~= nil and Ability.IsChannelling(tp)
    end
    return state.tp_flag
end

---Какую стойку хотим сейчас (nil — не менять).
---Приоритет: способность по герою → Bloodthorn на герое → телепорт → атака/под атакой/дуэль → бег → стоит.
---@param hero CHero
---@param t number
---@return Enum.DrunkenBrawlerState?
local function desired_stance(hero, t)
    if t < state.spell_until and ui.st_spell:Get() ~= 0 then
        return STANCE_BY_OPTION[ui.st_spell:Get()]
    end
    -- под Bloodthorn — всегда выбранная стойка (по умолчанию Earth), независимо от атаки и бега
    if t < state.bloodthorn_until and ui.st_bloodthorn:Get() ~= 0 then
        return STANCE_BY_OPTION[ui.st_bloodthorn:Get()]
    end
    -- читаем свиток телепорта — выбранная стойка (по умолчанию Storm)
    if ui.st_tp:Get() ~= 0 and guarded("tp_stance", is_teleporting, hero, t) then
        return STANCE_BY_OPTION[ui.st_tp:Get()]
    end
    local attacking = t < state.attacking_until
    local attacked = t < state.attacked_until
    local option
    if attacking and attacked then
        -- дуэль: по настройке — как «атакую», как «атакуют» или по предметам атакующего
        local mode = ui.st_both:Get()
        if mode == 0 then
            option = ui.st_attack:Get()
        elseif mode == 1 then
            option = ui.st_attacked:Get()
        else
            local chance = t < state.pierce_until and state.pierce_chance or 0
            if chance >= ui.st_pierce_min:Get() then
                option = ui.st_duel_pierce:Get()     -- уклонение пробивается → по умолчанию Earth
            else
                option = ui.st_duel_normal:Get()     -- уклонение работает → по умолчанию Storm
            end
        end
    elseif attacking then
        option = ui.st_attack:Get()
    elseif attacked then
        option = ui.st_attacked:Get()
    elseif NPC.IsRunning(hero) then
        option = ui.st_run:Get()
    else
        option = ui.st_idle:Get()
    end
    return STANCE_BY_OPTION[option]
end

---Переключает стойку к желаемой. true — приказ отдан в этом тике.
---@param hero CHero
---@param t number
---@return boolean
local function update_stance(hero, t)
    if not allowed(AB.brawler) or not can_act(hero) then return false end
    local brawler = NPC.GetAbility(hero, AB.brawler)
    if not brawler or Ability.GetLevel(brawler) < 1 then return false end
    ---@cast brawler CDrunkenBrawler
    -- Пока идёт замах Primal Split, стойку не трогаем: герой вот-вот исчезнет. В журнале матча 2026-12-08 на замах
    -- ульты пришлось три двойных нажатия подряд за 0.7 с — судя по повторам, стойка в это время не меняется.
    -- С версии 1.13 — ещё секунду после замаха: герой превращается 0.6 с (split_duration), нажатия в это время
    -- тоже были в журнале (9024.6 и 9025.0 при касте в 9024.0).
    local split = NPC.GetAbility(hero, AB.split)
    if split and Ability.IsInAbilityPhase(split) then state.split_cast_until = t + 1.0 end
    if t < state.split_cast_until then return false end
    -- версия 1.18: игрок сам нажал Drunken Brawler — какое-то время стойку не трогаем (в журнале 2026-12-09 игрок
    -- жал её девять раз подряд, а скрипт каждый раз возвращал свою)
    if t < state.stance_manual_until then return false end

    local current = DrunkenBrawler.GetState(brawler)
    local want = desired_stance(hero, t)
    if want ~= state.stance_want then
        state.stance_want, state.stance_tries = want, 0
    end

    -- Вторая половина двойного нажатия: спам-фильтр чита пропускал только один приказ за тик.
    local owed = state.stance_owed
    if owed ~= nil then
        if want ~= owed or t >= state.stance_next then
            state.stance_owed = nil         -- нужная стойка сменилась или фильтр так и не пустил: решаем заново
        elseif Humanizer.IsSafeToCastOrder() and Ability.IsCastable(brawler, NPC.GetMana(hero)) then
            state.stance_owed = nil
            Ability.CastNoTarget(brawler, false, false, false, ORDER_ID)
            reason = "auto_stance (second press)"
            order_done(t)
            return true
        else
            return false
        end
    end

    -- Пауза на обновление состояния прошла: запоминаем, куда ведёт одно нажатие, и проверяем двойное.
    if t >= state.stance_next then
        local from = state.stance_from
        if from ~= nil then
            if current ~= from then state.stance_after[from] = current end
            state.stance_from = nil
        end
        local burst = state.stance_burst
        if burst ~= nil then
            state.stance_burst = nil
            if current == burst then        -- из двух нажатий сработало одно
                state.stance_burst_fail = state.stance_burst_fail + 1
                log_line(string.format("stance: only one of two presses took effect%s, %.1f",
                    state.stance_burst_fail >= 2 and "; double press is off until the end of the match" or "", t))
            elseif current == want then
                state.stance_burst_fail = 0
            end
        end
    end
    if want == nil then return false end

    if current == want then
        state.stance_tries = 0
        return false
    end
    -- [допущение] один каст = следующая стойка по кругу; стоек три, значит хватит двух кастов.
    -- Если после трёх нажатий нужной стойки нет — допущение неверно, не спамим и пробуем снова через 5 с.
    if state.stance_tries >= 3 then
        if t >= state.stance_retry then state.stance_tries = 0 end
        return false
    end
    -- Версия 1.11: стойка — мгновенная способность без кулдауна, она ничего не прерывает, поэтому общую паузу между
    -- приказами скрипта не ждём (раньше нажатие стойки стояло в общей очереди) — только спам-фильтр чита.
    if t < state.stance_next or not Humanizer.IsSafeToCastOrder() or not Ability.IsCastable(brawler, NPC.GetMana(hero)) then
        return false
    end
    -- Два нажатия сразу — когда уже известно, что одно ведёт не в нужную стойку, а второе — в неё.
    local step = state.stance_after[current]
    local double = ui.st_fast:Get() and state.stance_burst_fail < 2 and step ~= nil and step ~= want
        and state.stance_after[step] == want
    local room = double and Humanizer.OrdersCanBeCastedThisTick() or nil
    Ability.CastNoTarget(brawler, false, false, false, ORDER_ID)
    if double then
        if type(room) == "number" and room >= 2 then
            Ability.CastNoTarget(brawler, false, false, false, ORDER_ID)
        else
            state.stance_owed = want        -- второе нажатие — следующим тиком
        end
        state.stance_burst = step
        reason = "auto_stance x2"
    else
        state.stance_from = current
    end
    state.stance_tries = state.stance_tries + 1
    state.stance_next = t + (double and 0.3 or 0.2)     -- даём состоянию обновиться перед следующим решением
    state.stance_retry = t + 5.0
    order_done(t)
    return true
end

--#endregion

--#region Колбэки -------------------------------------------------------------------------------

function script.OnUpdate()
    if not ui.enabled:Get() then
        state.hero, state.target = nil, nil
        return
    end
    local hero = Heroes.GetLocal()
    if hero ~= state.last_local then          -- имя героя сравниваем только при смене героя, а не каждый тик
        state.last_local = hero
        state.is_brewmaster = hero ~= nil and NPC.GetUnitName(hero) == HERO_NAME
    end
    if not hero or not state.is_brewmaster then
        state.hero, state.target = nil, nil
        return
    end
    state.hero = hero
    local player = Players.GetLocal()
    if not player or GameRules.IsPaused() then return end

    local t = GameRules.GetGameTime()
    scan_brewlings(hero, t)
    prune_brewlings()
    refresh_order(t)         -- версия 1.9: порядок комбо из меню
    guarded("pull_check", EX.pull_check, t)      -- версия 1.15: куда на деле уехала цель после Fire Pull
    if not Entity.IsAlive(hero) and not state.split_active then
        state.target = nil
        return
    end
    -- версия 1.10: Hit & Run следит за началом замаха героя и без события анимации
    if ui.hr_enabled:Get() and not state.split_active then guarded("hit_run", HR.poll, hero, t) end

    -- при открытом чате/консоли/магазине клавишу комбо не считаем нажатой; неназначенную — тоже
    local key_down = bind_down(ui.key)
    if not key_down then state.hr_moved = false end     -- шаг Hit & Run относится к зажатой клавише комбо
    poll_keys(t)             -- версия 1.4: переключатель побега и клавиши способностей брюлингов
    local have_brewlings = #state.brewlings > 0 and ui.sp_enabled:Get()
    local brewlings_on = have_brewlings and (key_down or ui.sp_auto:Get())
    update_target(hero, anchor_position(hero), key_down or brewlings_on, t)

    -- аварийный Primal Split и стойки: только когда герой сам на поле
    if not state.split_active then
        if allowed(AB.brawler) then scan_threats(hero, t) end
        reason = "emergency_split"
        if emergency_split(hero, t) then return end
        reason = "tp_split"
        if guarded("tp_split", EX.tp_split, hero, key_down, t) then return end
        reason = "auto_stance"
        if update_stance(hero, t) then return end
    end
    if not can_order(t) then return end

    -- версия 1.4: клавиши способностей брюлингов и модуль побега — раньше автоматики
    if #state.brewlings > 0 then
        reason = "brewling_key"
        if next(state.manual) and guarded("manual_keys", manual_cast, hero, t) then return end
        reason = "escape"
        if state.escape_on and guarded("escape", escape_brewlings, hero, t) then return end
    end

    -- авто-реакции брюлингов (сбить каст, снять бафф) — без клавиши и без цели
    reason = "brewling_reaction"
    -- версия 1.18: после реакции одного брюлинга остальные в том же тике делают своё по цели комбо
    if have_brewlings and ui.sp_react:Get() and react_brewlings(hero, t)
        and not (state.split_active and ui.sp_parallel:Get() and Humanizer.IsSafeToCastOrder()) then
        return
    end

    -- версия 1.4: килл-стил и командные предметы — когда герой сам на поле
    if not state.split_active then
        reason = "kill_steal"
        if guarded("kill_steal", kill_steal, hero, t) then return end
        reason = "team_items"
        if (key_down or ui.team_auto:Get()) and guarded("team_items", use_team_items, hero, t) then return end
    end

    -- Thunder Clap вне комбо: отдельная клавиша или авто
    if not key_down and not state.split_active and clap_standalone(hero, t) then return end

    local target = state.target
    if not target then return end
    reason = key_down and "brewlings (combo key)" or "brewlings (no key)"
    if brewlings_on and control_brewlings(hero, player, target, t) then return end
    if key_down and not state.split_active then
        reason = "combo (key held)"
        hero_combo(hero, player, target, t)
    end
end

---Источник события — существующий объект вражеской команды. Обращение к объекту, пришедшему из колбэка, идёт
---через pcall: чит может передать объект, который Entity.* не принимает (см. OnNpcSpawned ниже).
---@param source any
---@param hero CHero
---@return boolean
local function is_enemy_source(source, hero)
    if not source then return false end
    local ok, same = pcall(Entity.IsSameTeam, source, hero)
    return ok and not same
end

---Запоминает приказ герою или брюлингу, отданный не этим скриптом (версия 1.8): для строки на экране и журнала.
---В журнал идут применения способностей и любые приказы с чужой подписью; одинаковая строка — не чаще раза в секунду.
---@param data table
---@param hero CHero
local function note_other_order(data, hero)
    local npc = data.npc
    if npc and npc ~= hero then
        local ours = false
        for _, brewling in ipairs(state.brewlings) do
            if brewling.npc == npc then
                ours = true
                break
            end
        end
        if not ours then return end              -- приказ чужому юниту (курьер и т.п.)
    end
    -- тип приказа — число Enum.UnitOrder; целым или дробным его отдаёт чит, дока не говорит
    local order = type(data.order) == "number" and math.tointeger(data.order) or nil
    if not order then return end
    local id = type(data.identifier) == "string" and data.identifier or ""
    local ability = ""
    if data.ability then
        local ok, name = pcall(Ability.GetName, data.ability)
        if ok and type(name) == "string" then ability = name end
    end
    local t = GameRules.GetGameTime()
    state.other_order, state.other_id, state.other_ability, state.other_time = order, id, ability, t
    -- Версия 1.18. Авто-стойка узнаёт об атаке по самому приказу (игрока, Last Hit Helper и других скриптов), а не
    -- по началу замаха: к замаху стойка уже стоит. Сюда доходят приказы герою, приказы без юнита (их считаем
    -- приказами герою) и приказы своим брюлингам — чужие юниты отсечены выше.
    local UO = Enum.UnitOrder
    if order == UO.DOTA_UNIT_ORDER_ATTACK_TARGET or order == UO.DOTA_UNIT_ORDER_ATTACK_MOVE then
        HR.attacking(hero, t)
    elseif id == "" and (order == UO.DOTA_UNIT_ORDER_MOVE_TO_POSITION or order == UO.DOTA_UNIT_ORDER_MOVE_TO_TARGET) then
        HR.moving(hero, t)
    elseif order == UO.DOTA_UNIT_ORDER_CAST_NO_TARGET and ability == AB.brawler then
        -- стойку нажали не мы (свои нажатия идут без колбэка): пауза авто-стойки, незаконченные проверки — в сброс
        state.stance_manual_until = t + ui.st_manual_pause:Get()
        state.stance_from, state.stance_burst, state.stance_owed = nil, nil, nil
    end
    -- Primal Split нажат вручную: брюлингов ищем чаще, как после своего каста
    if order == UO.DOTA_UNIT_ORDER_CAST_NO_TARGET and ability == AB.split then
        state.fast_scan_until, state.next_scan = t + 3.0, 0.0
    end
    if ability ~= "" or id ~= "" then
        local line = string.format("other order: id='%s', order=%d, ability=%s", id, order, ability ~= "" and ability or "-")
        -- версия 1.13: у Fire Pull и приказа с вектором — ещё цель и точка: так видно, что шлёт игра при ручном касте
        if ability == AB.pull or order == Enum.UnitOrder.DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION then
            line = line .. EX.order_details(data)
        end
        if line ~= state.other_line or t - state.other_logged > 1.0 then
            state.other_line, state.other_logged = line, t
            log_line(string.format("%s, %.1f", line, t))
        end
    end
end

---Приказы, прошедшие через чит: игрока, других скриптов и свои, отданные с флагом callback. Свои узнаём по подписи
---ORDER_ID и пропускаем, остальные запоминаем. Сам приказ не трогаем: всегда возвращаем true (false отменил бы его),
---а ошибку разбора не пробрасываем — пишем в журнал и отключаем только этот модуль.
function script.OnPrepareUnitOrders(data)
    local hero = state.hero
    if hero and type(data) == "table" and data.identifier ~= ORDER_ID and not state.broken.order_source then
        local ok, err = pcall(note_other_order, data, hero)
        if not ok then
            state.broken.order_source = true
            pcall(Log.Write, "[BREW] module 'order_source' is disabled after an error: " .. tostring(err))
        end
    end
    return true
end

---Анимация юнита (версия 1.10): по замаху героя Hit & Run узнаёт начало атаки и время до удара. Ошибку разбора не
---пробрасываем (событие приходит на каждую анимацию каждого юнита) — пишем в журнал и отключаем только Hit & Run.
function script.OnUnitAnimation(data)
    local hero = state.hero
    if not hero or type(data) ~= "table" or state.broken.hit_run or not ui.hr_enabled:Get() then return end
    local ok, err = pcall(HR.animation, data, hero)
    if not ok then
        state.broken.hit_run = true
        pcall(Log.Write, "[BREW] module 'hit_run' is disabled after an error: " .. tostring(err))
    end
end

---Появился новый юнит: если это брюлинг — пересканировать список на ближайшем тике.
function script.OnNpcSpawned(npc)
    if not state.hero then return end
    -- В игре (2026-12-08) сюда приходили объекты, которые NPC.GetUnitName не принимает: «arg is not a NPC».
    -- Имя спрашиваем через pcall; если его узнать не удалось — пересканируем на всякий случай.
    local ok, name = pcall(NPC.GetUnitName, npc)
    if not ok or (name and is_brewling_name(name)) then
        state.next_scan = 0.0
    end
end

---Исчез юнит из списка брюлингов — пересканировать.
function script.OnEntityDestroy(entity)
    for _, brewling in ipairs(state.brewlings) do
        if brewling.npc == entity then
            state.next_scan = 0.0
            return
        end
    end
end

---Изменился инвентарь героя — обновить кэш предметов на ближайшем тике комбо.
function script.OnUnitInventoryUpdated(npc)
    if npc == state.hero then
        state.inventory_next = 0.0
    end
end

-- Ниже — колбэки, по которым определяется «по герою применили способность» и «героя атакуют».

---Снаряд, летящий в героя: атака дальнего боя или направленная способность.
function script.OnProjectile(data)
    local hero = state.hero
    local source = data.source
    if not hero or data.target ~= hero or not is_enemy_source(source, hero) then return end
    local t = GameRules.GetGameTime()
    if allowed(AB.brawler) then
        if data.isAttack then
            mark_attacked(t, source)
        elseif reacts_to(data.ability) then
            mark_spell(t)
        end
    end
    -- аварийный Primal Split: снаряд способности долетит не раньше, чем герой успеет применить ульту
    local speed = data.moveSpeed or 0     -- по доке поле есть всегда, но без него скрипт падать не должен
    if not data.isAttack and speed > 0 and ui.em_enabled:Get() and ui.em_projectile:Get() then
        local ult = NPC.GetAbility(hero, AB.split)
        local travel = Entity.GetAbsOrigin(source):Distance2D(Entity.GetAbsOrigin(hero)) / speed
        if ult and travel >= Ability.GetCastPoint(ult, true) + 0.1 then
            state.em_dodge_until = t + 0.3
        end
    end
end

---Линейный снаряд (скиллшот) врага, линия полёта которого проходит рядом с героем.
function script.OnLinearProjectileCreate(data)
    local hero = state.hero
    local source = data.source
    if not hero or not allowed(AB.brawler) or not ui.st_skillshots:Get() then return end
    if not is_enemy_source(source, hero) then return end
    local speed = data.velocity:Length2D()
    if speed <= 0 then return end
    local max_distance = data.distance > 0 and data.distance or 2000   -- дистанция может прийти нулевой
    local rel = Entity.GetAbsOrigin(hero) - data.origin
    local along = rel:Dot2D(data.velocity) / speed            -- проекция на направление полёта
    if along < 0 or along > max_distance + 250 then return end
    if rel:Length2DSqr() - along * along <= 300 * 300 then    -- ближе 300 к линии полёта
        mark_spell(GameRules.GetGameTime())
    end
end

---Дебафф на герое от врага: эффект Bloodthorn или способность с уроном.
function script.OnModifierCreate(entity, modifier)
    local hero = state.hero
    -- версия 1.13: центр Dream Coil (ошибку разбора не пробрасываем: колбэк идёт на каждый модификатор в игре)
    if hero and ui.sp_pull_coil:Get() then pcall(EX.note_coil, entity, modifier) end
    -- версия 1.16: отложенные удары врага по области — для сейва союзника
    if hero then pcall(EX.note_strike, entity, modifier, hero) end
    -- версия 1.19: вражеский Chronosphere — где стоит купол
    if hero and ui.sp_cyclone_chrono:Get() then pcall(EX.note_chrono, entity, modifier, hero) end
    if not hero or not allowed(AB.brawler) or entity ~= hero or not Modifier.IsDebuff(modifier) then return end
    local caster = Modifier.GetCaster(modifier)
    if not is_enemy_source(caster, hero) then return end
    local t = GameRules.GetGameTime()
    if ui.st_bloodthorn:Get() ~= 0 and is_bloodthorn_debuff(modifier) then
        state.bloodthorn_until = t + 0.6      -- дальше флаг продлевает опрос в scan_threats
        state.bloodthorn_next = 0.0
    end
    if reacts_to(Modifier.GetAbility(modifier)) then
        mark_spell(t)
    end
end

---Точное событие урона по герою. Вызывается только в unsafe mode; без него работают признаки выше.
function script.OnEntityHurt(data)
    local hero = state.hero
    local source = data.source
    if not hero or not allowed(AB.brawler) or data.target ~= hero then return end
    if not is_enemy_source(source, hero) then return end
    local t = GameRules.GetGameTime()
    if data.ability == nil then
        -- урон без способности — обычная атака; предметы смотрим, только если источник — NPC
        if Entity.IsNPC(source) then
            ---@cast source CNPC
            mark_attacked(t, source)
        else
            mark_attacked(t)
        end
    elseif reacts_to(data.ability) then
        mark_spell(t)
    end
end

--#endregion

--#region Оверлей -------------------------------------------------------------------------------

local font = Render.LoadFont("Arial", Enum.FontCreate.FONTFLAG_ANTIALIAS, 600)
local COLOR_TEXT = Color(255, 255, 255, 255)
local COLOR_SHADOW = Color(0, 0, 0, 220)
local COLOR_RING = Color(120, 200, 255, 160)
local COLOR_RING_READY = Color(120, 255, 140, 200)
local COLOR_TARGET = Color(255, 70, 70, 230)
local STANCE_VIEW = {
    [STANCE.DRUNKEN_BRAWLER_STATE_EARTH] = { key = "earth", color = Color(205, 160, 90, 255) },
    [STANCE.DRUNKEN_BRAWLER_STATE_STORM] = { key = "storm", color = Color(120, 190, 255, 255) },
    [STANCE.DRUNKEN_BRAWLER_STATE_FIRE] = { key = "fire", color = Color(255, 130, 50, 255) },
}

-- Кольцо радиуса: точки на земле пересчитываются, только когда герой сдвинулся или изменился радиус.
-- Пока герой стоит, на кадр остаётся одна проекция на точку вместо проекции и запроса высоты земли.
local RING_SEGMENTS = 40
local ring = {
    cell_x = math.huge, cell_y = math.huge, radius = -1,
    ---@type Vector[]
    points = {},
}
for i = 1, RING_SEGMENTS + 1 do ring.points[i] = Vector() end

---@param text string
---@param center Vec2   точка, по которой текст центрируется по горизонтали
---@param size number
---@param color Color
local function draw_text_centered(text, center, size, color)
    local text_size = Render.TextSize(font, size, text)
    local pos = Vec2(center.x - text_size.x / 2, center.y)
    Render.Text(font, size, text, Vec2(pos.x + 1, pos.y + 1), COLOR_SHADOW)
    Render.Text(font, size, text, pos, color)
end

---Окружность на земле: отрезки между спроецированными точками.
---@param center Vector
---@param radius number
---@param color Color
local function draw_world_circle(center, radius, color)
    local cell_x, cell_y = math.floor(center.x / 4), math.floor(center.y / 4)
    if cell_x ~= ring.cell_x or cell_y ~= ring.cell_y or radius ~= ring.radius then
        ring.cell_x, ring.cell_y, ring.radius = cell_x, cell_y, radius
        for i = 0, RING_SEGMENTS do
            local angle = i / RING_SEGMENTS * 2 * math.pi
            local x = center.x + math.cos(angle) * radius
            local y = center.y + math.sin(angle) * radius
            ring.points[i + 1]:Set(x, y, World.GetGroundZ(x, y))
        end
    end
    ---@type Vec2?
    local prev = nil
    for i = 1, RING_SEGMENTS + 1 do
        local point, visible = Render.WorldToScreen(ring.points[i])
        if visible and prev then
            Render.Line(prev, point, color, 1.5)
        end
        prev = visible and point or nil
    end
end

-- Кулдауны способностей брюлингов (версия 1.4). Путь иконок — как у самого чита в его журнале:
-- panorama/images/spellicons/<имя>_png.vtex_c. Если иконка не загрузилась, рисуется короткая подпись.
local CD_ABILITIES = {
    earth = { AB.boulder },
    storm = { AB.dispel, AB.cyclone, AB.wind_walk },
    fire = { AB.pull },
    void = { AB.pulse },
}
local CD_SHORT = {
    [AB.boulder] = "HB", [AB.dispel] = "DM", [AB.cyclone] = "CY", [AB.wind_walk] = "WW", [AB.pull] = "FP", [AB.pulse] = "AP",
}
---@type table<string, integer>
local cd_icons = {}
for _, list in pairs(CD_ABILITIES) do
    for _, name in ipairs(list) do
        local ok, handle = pcall(Render.LoadImage, "panorama/images/spellicons/" .. name .. "_png.vtex_c")
        if ok and handle then cd_icons[name] = handle end
    end
end
for _, toggle in ipairs(TOGGLES) do              -- версия 1.7: иконки способностей героя для отдельной полосы
    if not cd_icons[toggle.ability] then
        local ok, handle = pcall(Render.LoadImage, spell_icon(toggle.ability))
        if ok and handle then cd_icons[toggle.ability] = handle end
    end
end
local COLOR_ICON = Color(255, 255, 255, 255)
local COLOR_ICON_CD = Color(90, 90, 90, 230)

---Ряд иконок способностей под каждым брюлингом: готовая — яркая, на кулдауне — тёмная с секундами.
local function draw_cooldowns()
    local size = ui.ov_cd_size:Get()
    local offset = ui.ov_cd_offset:Get()
    for _, brewling in ipairs(state.brewlings) do
        local list = CD_ABILITIES[brewling.kind]
        if list and npc_valid(brewling.npc) then
            local screen, visible = Render.WorldToScreen(Entity.GetAbsOrigin(brewling.npc))
            if visible then
                local x = math.floor(screen.x - (#list * (size + 2) - 2) / 2)
                local y = math.floor(screen.y + offset)
                for i, name in ipairs(list) do
                    local ability = NPC.GetAbility(brewling.npc, name)
                    if ability and Ability.GetLevel(ability) > 0 then
                        local cooldown = Ability.GetCooldown(ability)
                        local left = x + (i - 1) * (size + 2)
                        local handle = cd_icons[name]
                        if handle then
                            Render.Image(handle, Vec2(left, y), Vec2(size, size), cooldown > 0 and COLOR_ICON_CD or COLOR_ICON, 4.0)
                        else
                            draw_text_centered(CD_SHORT[name], Vec2(left + size / 2, y - 14), 12, cooldown > 0 and COLOR_ICON_CD or COLOR_TEXT)
                        end
                        if cooldown > 0 then
                            draw_text_centered(string.format(cooldown >= 10 and "%.0f" or "%.1f", cooldown),
                                Vec2(left + size / 2, y + size / 2 - 7), 14, COLOR_TEXT)
                        end
                    end
                end
            end
        end
    end
end

-- ===== Источник приказа (версия 1.8) =====
---@type fun(text: table<string, string>)
local draw_source
do
    local SOURCE_SECONDS = 4.0               -- сколько секунд строка остаётся на экране
    local COLOR_SOURCE = Color(255, 225, 120, 255)
    local COLOR_SOURCE_OLD = Color(200, 200, 200, 190)
    -- Подписи модулей скрипта (значения reason в OnUpdate); в журнал идут сами значения, на экран — подписи
    local REASON_TEXT = {
        en = { emergency_split = "emergency Primal Split", auto_stance = "auto stance", brewling_key = "brewling ability key",
            escape = "brewlings escape", brewling_reaction = "brewling auto reaction", kill_steal = "kill steal with Thunder Clap",
            team_items = "team item", clap_key = "Clap-only key", auto_clap = "auto Clap",
            ["brewlings (combo key)"] = "brewlings (combo key)", ["brewlings (no key)"] = "brewlings (no key)",
            ["combo (key held)"] = "combo (key held)", hit_run = "Hit & Run (step between attacks)",
            tp_split = "Primal Split to cancel a TP", ["auto_stance x2"] = "auto stance (double press)",
            ["auto_stance (second press)"] = "auto stance (second press)",
            cant_attack = "Hit & Run (the hero can't attack)" },
        ru = { emergency_split = "аварийный Primal Split", auto_stance = "авто-стойка", brewling_key = "клавиша способности брюлинга",
            escape = "побег брюлингов", brewling_reaction = "авто-реакция брюлинга", kill_steal = "добивание через Thunder Clap",
            team_items = "командный предмет", clap_key = "клавиша «только Clap»", auto_clap = "авто-Clap",
            ["brewlings (combo key)"] = "брюлинги (клавиша комбо)", ["brewlings (no key)"] = "брюлинги (без клавиши)",
            ["combo (key held)"] = "комбо (клавиша зажата)", hit_run = "Hit & Run (шаг между ударами)",
            tp_split = "Primal Split ради сбития TP", ["auto_stance x2"] = "авто-стойка (двойное нажатие)",
            ["auto_stance (second press)"] = "авто-стойка (второе нажатие)",
            cant_attack = "Hit & Run (герой не может атаковать)" },
    }
    -- Вид приказа для строки «не скрипт»: ключ в TEXT. Остальные приказы показываются номером.
    local UO = Enum.UnitOrder
    local ORDER_KIND = {
        [UO.DOTA_UNIT_ORDER_MOVE_TO_POSITION] = "move", [UO.DOTA_UNIT_ORDER_MOVE_TO_TARGET] = "move",
        [UO.DOTA_UNIT_ORDER_MOVE_TO_DIRECTION] = "move", [UO.DOTA_UNIT_ORDER_ATTACK_MOVE] = "attack",
        [UO.DOTA_UNIT_ORDER_ATTACK_TARGET] = "attack", [UO.DOTA_UNIT_ORDER_CAST_POSITION] = "cast",
        [UO.DOTA_UNIT_ORDER_CAST_TARGET] = "cast", [UO.DOTA_UNIT_ORDER_CAST_TARGET_TREE] = "cast",
        [UO.DOTA_UNIT_ORDER_CAST_NO_TARGET] = "cast", [UO.DOTA_UNIT_ORDER_CAST_TOGGLE] = "cast",
        [UO.DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION] = "cast", [UO.DOTA_UNIT_ORDER_HOLD_POSITION] = "stop",
        [UO.DOTA_UNIT_ORDER_STOP] = "stop",
    }

    ---Строки вверху экрана: последний приказ скрипта и последний приказ не от скрипта, пока им меньше 4 секунд.
    function draw_source(text)
        local t = GameRules.GetGameTime()
        local x = Render.ScreenSize().x / 2
        local y = ui.ov_source_y:Get()
        local own_age = t - state.own_time
        if state.own_reason and own_age >= 0 and own_age <= SOURCE_SECONDS then
            local label = REASON_TEXT[lang][state.own_reason] or state.own_reason
            draw_text_centered(string.format(text.src_own, label, own_age), Vec2(x, y), 16,
                own_age < 1.0 and COLOR_SOURCE or COLOR_SOURCE_OLD)
            y = y + 20
        end
        local order = state.other_order
        local age = t - state.other_time
        if order and ui.ov_source_other:Get() and age >= 0 and age <= SOURCE_SECONDS then
            local kind = ORDER_KIND[order]
            local what = kind and text[kind] or string.format("%s %d", text.order, order)
            if state.other_ability ~= "" then what = what .. " " .. state.other_ability end
            local line = state.other_id ~= "" and string.format(text.src_signed, state.other_id, what, age)
                or string.format(text.src_manual, what, age)
            draw_text_centered(line, Vec2(x, y), 16, age < 1.0 and COLOR_TEXT or COLOR_SOURCE_OLD)
        end
    end
end

-- ===== Переключатели на панели способностей (версия 1.7) =====
-- Имена панелей HUD — не из доки API и не по памяти, а из файлов игры (pak01_dir.vpk, снимок 2026-12-08):
--   panorama/layout/hud/hud_reborn.vxml_c — список способностей DOTAAbilityList с id "abilities"; среди панелей
--     над ним есть "AbilitiesAndStatBranch", "center_block", "lower_hud";
--   panorama/layout/hud/dota_hud_ability_panel.vxml_c — в панели способности кнопка "AbilityButton" и картинка
--     "AbilityImage".
-- Сами панели способностей игра создаёт на лету, их id в файлах нет — поэтому перебираются дети списка.
-- Способность к панели подбирается по адресу картинки (GetImageSrc); если в адресе имён нет — по порядку: видимые
-- способности юнита слева направо. Не вышло ни так, ни так — рисуется отдельная полоса значков.
-- В игре не проверено: что нашлось, один раз пишется в журнал строкой «[BREW] panel: ...».
---@class PanelCell
---@field toggle AbilityToggle
---@field x number               прямоугольник значка способности на экране
---@field y number
---@field w number
---@field h number
---@field icon boolean           значок рисует сам скрипт (отдельная полоса), а не игра

---@class PanelMark
---@field toggle AbilityToggle
---@field x integer
---@field y integer
---@field w integer
---@field h integer

local panel = {
    frame = 0,                   -- счётчик кадров OnDraw
    ---@type UIPanel?
    list = nil,                  -- найденный список способностей HUD
    lookup_frame = -1000,
    layout_frame = -1000,
    ---@type PanelCell[]
    cells = {},
    ---@type PanelMark[]
    marks = {},                  -- метки последнего кадра: по ним проверяется клик
    click_frame = -1000,
    ---@type table<string, boolean>
    logged = {},                 -- какие варианты «что нашлось» уже записаны в журнал
    -- версия 1.19: метки на предметах инвентаря
    ---@type table<string, AbilityToggle>
    item_toggle = {},            -- внутреннее имя предмета -> его переключатель
    ---@type {rows: UIPanel[], neutral: UIPanel?}?
    inv = nil,                   -- найденные панели инвентаря HUD: ряды слотов и слот нейтрального предмета
    inv_lookup = -1000,
    item_frame = -1000,
    ---@type PanelCell[]
    item_cells = {},
    ---@type table<string, AbilityToggle|false>
    src_cache = {},              -- адрес картинки слота -> переключатель предмета (false — предмет не из комбо)
    ---@type fun(hero: CHero, player: CPlayer, text: table<string, string>)?
    draw_items = nil,
}

---@type fun(source: string): boolean
local panel_click
---@type fun(hero: CHero, player: CPlayer, text: table<string, string>)
local draw_panel
-- Остальное — в блоке: у главной функции Lua предел в 200 локальных переменных.
do
    local HUD_ANCHORS = { "AbilitiesAndStatBranch", "center_block", "lower_hud" }
    local HUD_LIST, HUD_BUTTON, HUD_IMAGE = "abilities", "AbilityButton", "AbilityImage"
    local PANEL_REFRESH = 8          -- раз во столько кадров пересчитываются ячейки (панели HUD опрашивать недёшево)
    local PANEL_LOOKUP = 120         -- раз во столько кадров повторяется поиск списка способностей, если его нет
    local PANEL_DEBOUNCE = 12        -- столько кадров после переключения новые клики не считаются

    local COLOR_MARK_ON = Color(38, 112, 52, 235)
    local COLOR_MARK_OFF = Color(128, 40, 40, 235)
    local COLOR_MARK_EDGE = Color(255, 255, 255, 70)
    local COLOR_MARK_HOVER = Color(255, 255, 255, 235)
    local COLOR_TIP_BG = Color(0, 0, 0, 215)

    ---Список способностей в HUD игры: найденная панель запоминается, пока она жива.
    ---@return UIPanel?
    local function hud_ability_list()
        local list = panel.list
        if list then
            local ok, valid = pcall(list.IsValid, list)
            if ok and valid then return list end
            panel.list = nil
        end
        if panel.frame - panel.lookup_frame < PANEL_LOOKUP then return nil end
        panel.lookup_frame = panel.frame
        for _, anchor in ipairs(HUD_ANCHORS) do
            local ok, root = pcall(Panorama.GetPanelByName, anchor, false)
            if ok and root then
                local found, child = pcall(root.FindChildTraverse, root, HUD_LIST)
                if found and child then
                    panel.list = child
                    return child
                end
            end
        end
        return nil
    end

    ---Экранный прямоугольник панели HUD или nil, если он пустой либо выходит за экран.
    ---@param p UIPanel
    ---@param screen Vec2
    ---@param use_js boolean  считать через JS-функцию игры (второй способ из доки GetBounds)
    ---@return number? x
    ---@return number? y
    ---@return number? w
    ---@return number? h
    local function panel_rect(p, screen, use_js)
        local ok, b = pcall(p.GetBounds, p, use_js)
        if ok and type(b) == "table" and type(b.x) == "number" and type(b.y) == "number"
            and type(b.w) == "number" and type(b.h) == "number"
            and b.w >= 8 and b.h >= 8 and b.x >= 0 and b.y >= 0 and b.x + b.w <= screen.x + 1 and b.y + b.h <= screen.y + 1 then
            return b.x, b.y, b.w, b.h
        end
        return nil
    end

    ---Видимые панели способностей слева направо: прямоугольник кнопки и адрес картинки.
    ---@param list UIPanel
    ---@param screen Vec2
    ---@param image_id? string  id картинки внутри слота (по умолчанию — картинка способности)
    ---@return {x: number, y: number, w: number, h: number, src: string}[]
    local function hud_slots(list, screen, image_id)
        local slots = {}
        local ok, count = pcall(list.GetChildCount, list)
        if not ok or type(count) ~= "number" or count < 1 then return slots end
        -- С нуля или с единицы считает индексы GetChild, дока не говорит. Спрашиваем индекс первого ребёнка и за
        -- границы списка не выходим: что вернёт чит на несуществующий индекс, неизвестно.
        local base = 0
        local has_first, first = pcall(list.GetFirstChild, list)
        if has_first and first then
            local got, at = pcall(list.GetChildIndex, list, first)
            if got and at == 1 then base = 1 end
        end
        for i = base, base + count - 1 do
            local found, slot = pcall(list.GetChild, list, i)
            if found and slot then
                local shown, visible = pcall(slot.IsVisible, slot)
                if shown and visible then
                    local has_button, button = pcall(slot.FindChildTraverse, slot, HUD_BUTTON)
                    local target = has_button and button or slot
                    local x, y, w, h = panel_rect(target, screen, false)
                    if not x then x, y, w, h = panel_rect(target, screen, true) end
                    if x and y and w and h then
                        local src = ""
                        local has_image, image = pcall(slot.FindChildTraverse, slot, image_id or HUD_IMAGE)
                        if has_image and image then
                            local got, value = pcall(image.GetImageSrc, image)
                            if got and type(value) == "string" then src = value end
                        end
                        slots[#slots + 1] = { x = x, y = y, w = w, h = h, src = src }
                    end
                end
            end
        end
        table.sort(slots, function(a, b) return a.x < b.x end)
        return slots
    end

    ---Адрес картинки показывает именно эту способность: имя должно стоять в адресе целиком.
    ---«…/brewmaster_primal_split_png.vtex» подходит, «…/brewmaster_primal_split_cancel_png.vtex» — нет.
    ---@param src string
    ---@param ability string
    ---@return boolean
    local function src_is(src, ability)
        local from, to = src:find(ability, 1, true)
        if not from then return false end
        local rest = src:sub(to + 1)
        return rest == "" or rest:sub(1, 4) == "_png" or rest:find("^[^%w_]") ~= nil
    end

    -- Версия 1.14: значок способности может называться иначе, чем она сама. У Drunken Brawler он свой на каждую
    -- стойку — имена из файлов игры (pak01_dir.vpk, panorama/images/spellicons/brewmaster_drunken_brawler_*_png).
    ---@type table<string, string[]>
    local ICON_VARIANTS = { [AB.brawler] = { "_earth", "_storm", "_fire", "_void", "_active", "_crit", "_miss" } }

    ---Адрес картинки показывает эту способность: её имя или один из вариантов её значка.
    ---@param src string
    ---@param ability string
    ---@return boolean
    local function src_has(src, ability)
        if src_is(src, ability) then return true end
        for _, suffix in ipairs(ICON_VARIANTS[ability] or {}) do
            if src_is(src, ability .. suffix) then return true end
        end
        return false
    end

    ---Чьи способности сейчас на панели: юнит под запросом (клик по чужому юниту), иначе первый выделенный.
    ---@param player CPlayer
    ---@return CNPC?
    local function panel_unit(player)
        local ok, unit = pcall(Player.GetQueryUnit, player)
        if ok and unit then return unit end
        local got, selected = pcall(Player.GetSelectedUnits, player)
        if got and type(selected) == "table" then
            local _, first = next(selected)
            return first
        end
        return nil
    end

    ---"hero", вид брюлинга или nil, если юнит не наш.
    ---@param unit CNPC
    ---@param hero CHero
    ---@return string?
    local function panel_owner(unit, hero)
        if unit == hero then return "hero" end
        for _, brewling in ipairs(state.brewlings) do
            if brewling.npc == unit then return brewling.kind end
        end
        return nil
    end

    ---Имена способностей юнита в том порядке, в каком их показывает панель: без скрытых и без талантов.
    ---@param unit CNPC
    ---@param skip_innate boolean  не считать пассивные врождённые способности (в HUD у них своё место)
    ---@return string[]
    local function shown_abilities(unit, skip_innate)
        local names = {}
        for i = 0, 23 do
            local ability = NPC.GetAbilityByIndex(unit, i)
            if ability and not Ability.IsHidden(ability) and not Ability.IsAttributes(ability)
                and not (skip_innate and Ability.IsInnatePassive(ability)) then
                names[#names + 1] = Ability.GetName(ability)
            end
        end
        return names
    end

    ---Ячейки над панелью игры: к видимым панелям способностей подбираются переключатели.
    ---@param hero CHero
    ---@param player CPlayer
    ---@param screen Vec2
    ---@return PanelCell[]? cells  nil — панель найти или разобрать не удалось
    ---@return string how          способ сопоставления или причина неудачи (для журнала)
    local function hud_cells(hero, player, screen)
        local list = hud_ability_list()
        if not list then return nil, "HUD list not found" end
        local slots = hud_slots(list, screen)
        if #slots == 0 then return nil, "HUD list has no visible slots" end
        local unit = panel_unit(player)
        local owner = unit and panel_owner(unit, hero) or nil
        if unit and not owner then return {}, "HUD, foreign unit" end

        ---@type PanelCell[]
        local cells = {}
        -- 1) по адресу картинки
        for _, slot in ipairs(slots) do
            for _, toggle in ipairs(TOGGLES) do
                if (not owner or toggle.unit == owner) and src_has(slot.src, toggle.ability) then
                    cells[#cells + 1] = { toggle = toggle, x = slot.x, y = slot.y, w = slot.w, h = slot.h, icon = false }
                    break
                end
            end
        end
        if #cells > 0 then return cells, "HUD by image" end

        -- 2) по порядку: число видимых способностей юнита должно совпасть с числом панелей
        if not unit then return nil, "HUD unit unknown" end
        local names = shown_abilities(unit, true)
        if #names ~= #slots then names = shown_abilities(unit, false) end
        if #names ~= #slots then
            return nil, string.format("HUD order mismatch: %d slots, %d abilities", #slots, #names)
        end
        for i, slot in ipairs(slots) do
            local toggle = TOGGLE_BY_ABILITY[names[i]]
            if toggle then
                cells[#cells + 1] = { toggle = toggle, x = slot.x, y = slot.y, w = slot.w, h = slot.h, icon = false }
            end
        end
        return cells, "HUD by order"
    end

    ---Отдельная полоса значков в нижней части экрана: способности героя (вне Primal Split) и живых брюлингов.
    ---@param screen Vec2
    ---@return PanelCell[]
    local function strip_cells(screen)
        ---@type table<string, boolean>
        local kinds = { hero = not state.split_active }
        for _, brewling in ipairs(state.brewlings) do kinds[brewling.kind] = true end
        ---@type AbilityToggle[]
        local list = {}
        for _, toggle in ipairs(TOGGLES) do
            if kinds[toggle.unit] then list[#list + 1] = toggle end
        end
        local size = math.floor(40 * ui.pn_scale:Get() / 100)
        local gap = math.floor(size * 0.35)
        local x = math.floor(screen.x / 2 - (#list * (size + gap) - gap) / 2) + ui.pn_strip_x:Get()
        local y = math.floor(screen.y * 0.74) + ui.pn_strip_y:Get()
        ---@type PanelCell[]
        local cells = {}
        for i, toggle in ipairs(list) do
            cells[i] = { toggle = toggle, x = x + (i - 1) * (size + gap), y = y, w = size, h = size, icon = true }
        end
        return cells
    end

    ---Пересчитывает ячейки по настройке «Ability toggles»; каждый новый вариант результата пишет в журнал один раз.
    ---@param hero CHero
    ---@param player CPlayer
    ---@param screen Vec2
    local function refresh_cells(hero, player, screen)
        ---@type PanelCell[]?
        local cells = nil
        local how = "strip"
        if ui.pn_mode:Get() == 1 then
            cells, how = hud_cells(hero, player, screen)
            if not cells then how = "strip, because " .. how end
        end
        if not cells then cells = strip_cells(screen) end
        panel.cells = cells
        local key = how .. "/" .. #cells
        if not panel.logged[key] then
            panel.logged[key] = true
            local first = cells[1]
            log_line(string.format("panel: %s, marks %d%s, screen %.0fx%.0f", how, #cells,
                first and string.format(", first %.0f,%.0f %.0fx%.0f", first.x, first.y, first.w, first.h) or "", screen.x, screen.y))
        end
    end

    ---Клик по метке под курсором. true — курсор был на метке (одно нажатие могут увидеть и событие, и опрос мыши —
    ---переключаем один раз, но клик считаем своим в обоих случаях).
    ---@param source string
    ---@return boolean
    function panel_click(source)
        for _, mark in ipairs(panel.marks) do
            if Input.IsCursorInRect(mark.x, mark.y, mark.w, mark.h) then
                if panel.frame - panel.click_frame >= PANEL_DEBOUNCE then
                    panel.click_frame = panel.frame
                    flip(mark.toggle, source)
                end
                return true
            end
        end
        return false
    end

    ---Рисует одну метку ВКЛ/ВЫКЛ и запоминает её прямоугольник для клика (версия 1.19: общая для способностей и
    ---предметов). Возвращает метку и «курсор на ней».
    ---@param toggle AbilityToggle
    ---@param text table<string, string>
    ---@param font_size integer
    ---@param cx number          левый край и ширина значка, к которому относится метка
    ---@param cw number
    ---@param y integer          верх метки
    ---@param min_part number    наименьшая ширина метки в долях ширины значка
    ---@param pad integer        поля вокруг подписи: по ширине и по высоте
    ---@param tall integer
    ---@return PanelMark mark
    ---@return boolean hovered
    local function draw_mark(toggle, text, font_size, cx, cw, y, min_part, pad, tall)
        local on = allowed(toggle.ability)
        local label = on and text.on or text.off
        local w = math.floor(math.max(cw * min_part, Render.TextSize(font, font_size, label).x + pad))
        local h = font_size + tall
        local x = math.floor(cx + (cw - w) / 2)
        local hovered = Input.IsCursorInRect(x, y, w, h)
        Render.FilledRect(Vec2(x, y), Vec2(x + w, y + h), on and COLOR_MARK_ON or COLOR_MARK_OFF, 4.0)
        Render.Rect(Vec2(x, y), Vec2(x + w, y + h), hovered and COLOR_MARK_HOVER or COLOR_MARK_EDGE, 4.0, Enum.DrawFlags.None, 1.0)
        draw_text_centered(label, Vec2(x + w / 2, y + tall // 2 - 1), font_size, COLOR_TEXT)
        local mark = { toggle = toggle, x = x, y = y, w = w, h = h }
        panel.marks[#panel.marks + 1] = mark
        return mark, hovered
    end

    ---Подсказка над меткой под курсором (что именно она включает) и запасной способ поймать клик по ней.
    ---@param hover PanelMark
    ---@param text table<string, string>
    ---@param screen Vec2
    local function mark_tip(hover, text, screen)
        local can_click = ui.pn_click:Get()
        local tip = lang == "ru" and hover.toggle.ru or hover.toggle.en
        if can_click then tip = tip .. " — " .. text.click end
        local tip_size = Render.TextSize(font, 13, tip)
        local tx = math.floor(math.max(4, math.min(hover.x + hover.w / 2 - tip_size.x / 2 - 6, screen.x - tip_size.x - 16)))
        local ty = math.floor(hover.y - tip_size.y - 12)
        Render.FilledRect(Vec2(tx, ty), Vec2(tx + tip_size.x + 12, ty + tip_size.y + 6), COLOR_TIP_BG, 4.0)
        Render.Text(font, 13, tip, Vec2(tx + 6, ty + 3), COLOR_TEXT)
        -- запасной способ поймать клик, если чит не прислал событие мыши в OnKeyEvent
        if can_click and Input.IsKeyDownOnce(Enum.ButtonCode.KEY_MOUSE1, false) then
            panel_click("poll")
        end
    end

    ---Рисует метки ВКЛ/ВЫКЛ над значками способностей и запоминает их прямоугольники для клика.
    ---@param hero CHero
    ---@param player CPlayer
    ---@param text table<string, string>
    function draw_panel(hero, player, text)
        local screen = Render.ScreenSize()
        if panel.frame - panel.layout_frame >= PANEL_REFRESH then
            panel.layout_frame = panel.frame
            refresh_cells(hero, player, screen)
        end
        local scale = ui.pn_scale:Get() / 100
        local shift = ui.pn_offset:Get()
        local font_size = math.max(10, math.floor(13 * scale))
        ---@type PanelMark?
        local hover = nil
        for _, cell in ipairs(panel.cells) do
            local toggle = cell.toggle
            local on = allowed(toggle.ability)
            if cell.icon then
                local handle = cd_icons[toggle.ability]
                if handle then
                    Render.Image(handle, Vec2(cell.x, cell.y), Vec2(cell.w, cell.h), on and COLOR_ICON or COLOR_ICON_CD, 4.0)
                else
                    Render.FilledRect(Vec2(cell.x, cell.y), Vec2(cell.x + cell.w, cell.y + cell.h), COLOR_TIP_BG, 4.0)
                    draw_text_centered(toggle.short, Vec2(cell.x + cell.w / 2, cell.y + cell.h / 2 - 7), 13, COLOR_TEXT)
                end
            end
            local mark, hovered = draw_mark(toggle, text, font_size, cell.x, cell.w, math.floor(cell.y - (font_size + 6) - 3 + shift), 0.72, 10, 6)
            if hovered then hover = mark end
        end
        if hover then mark_tip(hover, text, screen) end
    end

    -- ===== Метки на предметах инвентаря (версия 1.19) =====
    -- Имена панелей — из файлов игры (pak01_dir.vpk, снимок 2026-12-09): в hud/hud_reborn.vxml_c инвентарь
    -- DOTAInventory с id "inventory" и слот нейтрального предмета "inventory_neutral_slot"; в
    -- hud/dota_hud_inventory.vxml_c ряды слотов "inventory_list" и "inventory_list2". Сами слоты игра создаёт на
    -- лету — это те же панели, что у способностей (hud/dota_hud_ability_panel.vxml_c: кнопка "AbilityButton",
    -- картинка предмета "ItemImage"), поэтому перебираются дети рядов. Вложенность панелей по файлам не
    -- восстановить, поэтому ряды и нейтральный слот ищутся от нескольких панелей-якорей по очереди.
    -- [допущение] Адрес картинки предмета — "…/items/<имя без item_>_png…" (по такому пути иконки предметов грузит
    -- сам чит); если адреса нет, предмет слота берётся по номеру: NPC.GetItemByIndex, номера с нуля, по три в ряду
    -- (что шесть главных слотов идут первыми, в доке сказано только у NPC.GetItem: «1-6 slots and neutral item»).
    -- В игре не проверено: что нашлось, один раз пишется в журнал строкой «[BREW] items: ...».
    local INV_ANCHORS = { "inventory", "center_block", "lower_hud" }
    local INV_ROWS, INV_NEUTRAL, INV_IMAGE, INV_COLUMNS = { "inventory_list", "inventory_list2" }, "inventory_neutral_slot", "ItemImage", 3

    -- Переключатели предметов: у каждого предмета комбо — тот же вид, что у переключателя способности (читается
    -- через allowed(), пишется в меню). В общий список TOGGLES (панель способностей, отдельная полоса) не входят.
    do
        ---@param names string[]
        ---@param label string
        ---@param list CMenuMultiSelect|CMenuMultiComboBox
        local function item_toggle(names, label, list)
            ---@type AbilityToggle
            local toggle = { unit = "hero", ability = "item:" .. label, short = label, en = label .. " in the combo", ru = label .. " в комбо",
                get = function() return list:Get(label) end,
                set = function(on)
                    list:Set(label, on)
                    state.inventory_next = 0.0       -- кэш предметов комбо пересобрать сразу
                end }
            TOGGLE_BY_ABILITY[toggle.ability] = toggle
            for _, name in ipairs(names) do panel.item_toggle[name] = toggle end
        end
        for _, def in ipairs(ITEMS) do item_toggle(def.names, def.label, def.neutral and ui.neutral or ui.items) end
        item_toggle(BLINKS, "Blink", ui.combo_order)
    end

    ---Панели инвентаря HUD: ряды слотов и слот нейтрального предмета. Найденное запоминается, пока панели живы.
    ---@return UIPanel[]? rows
    ---@return UIPanel? neutral
    local function hud_inventory()
        local inv = panel.inv
        if inv then
            local ok, valid = pcall(inv.rows[1].IsValid, inv.rows[1])
            if ok and valid then return inv.rows, inv.neutral end
            panel.inv = nil
        end
        if panel.frame - panel.inv_lookup < PANEL_LOOKUP then return nil, nil end
        panel.inv_lookup = panel.frame
        ---@type UIPanel[], UIPanel?
        local rows, neutral = {}, nil
        for _, anchor in ipairs(INV_ANCHORS) do
            local ok, root = pcall(Panorama.GetPanelByName, anchor, false)
            if ok and root then
                if #rows == 0 then
                    for _, id in ipairs(INV_ROWS) do
                        local found, line = pcall(root.FindChildTraverse, root, id)
                        if found and line then rows[#rows + 1] = line end
                    end
                end
                if not neutral then
                    local found, slot = pcall(root.FindChildTraverse, root, INV_NEUTRAL)
                    if found and slot then neutral = slot end
                end
            end
        end
        if #rows == 0 then return nil, nil end
        panel.inv = { rows = rows, neutral = neutral }
        return rows, neutral
    end

    ---Переключатель предмета по адресу картинки слота. Имя файла должно стоять в адресе целиком:
    ---«…/blink_png.vtex» — это item_blink, «…/arcane_blink_png.vtex» — уже item_arcane_blink.
    ---@param src string
    ---@return AbilityToggle?
    local function src_toggle(src)
        local known = panel.src_cache[src]
        if known == nil then
            known = false
            for name, toggle in pairs(panel.item_toggle) do
                local short = "/" .. (name:gsub("^item_", ""))
                if src:find(short .. "_png", 1, true) or src:find(short .. ".", 1, true) then
                    known = toggle
                    break
                end
            end
            panel.src_cache[src] = known
        end
        return known or nil
    end

    ---Переключатель нейтрального предмета героя: первый предмет из списка «Neutral items», который у него есть.
    ---@param hero CHero
    ---@return AbilityToggle?
    local function neutral_toggle(hero)
        for _, def in ipairs(ITEMS) do
            if def.neutral then
                for _, name in ipairs(def.names) do
                    if NPC.GetItem(hero, name, true) then return panel.item_toggle[name] end
                end
            end
        end
        return nil
    end

    ---Ячейки на слотах инвентаря героя. Главные слоты: предмет — по картинке слота, а если адреса картинки нет — по
    ---номеру слота; нейтральный слот: по нейтральному предмету из списка, который есть у героя.
    ---@param hero CHero
    ---@param player CPlayer
    ---@param screen Vec2
    ---@return PanelCell[]? cells  nil — инвентарь в HUD не найден
    ---@return string how
    local function item_cells(hero, player, screen)
        local rows, neutral = hud_inventory()
        if not rows then return nil, "inventory not found" end
        local unit = panel_unit(player)
        if unit and unit ~= hero then return {}, "inventory, foreign unit" end
        ---@type PanelCell[]
        local cells = {}
        local by_image, by_slot, has_neutral = 0, 0, 0
        -- Сначала — по картинкам. Слоты, у которых предмет по картинке не узнан, запоминаются с их номером: место в
        -- ряду — по положению слота, если известен прямоугольник ряда (пустой слот игра могла скрыть), иначе по порядку.
        ---@type {slot: {x: number, y: number, w: number, h: number, src: string}, index: integer}[]
        local unknown = {}
        for row_index, line in ipairs(rows) do
            local rx, _, rw = panel_rect(line, screen, false)
            if not rx then rx, _, rw = panel_rect(line, screen, true) end
            for order, slot in ipairs(hud_slots(line, screen, INV_IMAGE)) do
                local toggle = slot.src ~= "" and src_toggle(slot.src) or nil
                if toggle then
                    by_image = by_image + 1
                    cells[#cells + 1] = { toggle = toggle, x = slot.x, y = slot.y, w = slot.w, h = slot.h, icon = false }
                else
                    local column = order - 1
                    if rx and rw and rw > 0 then
                        column = math.max(0, math.min(INV_COLUMNS - 1, math.floor((slot.x + slot.w / 2 - rx) / (rw / INV_COLUMNS))))
                    end
                    unknown[#unknown + 1] = { slot = slot, index = (row_index - 1) * INV_COLUMNS + column }
                end
            end
        end
        -- Затем — по номеру слота: для слотов без адреса картинки, а если по картинкам не узнан ни один предмет (адреса
        -- оказались не про предметы) — для всех. Когда картинки работают, слот с неузнанной картинкой — предмет не из комбо.
        for _, entry in ipairs(unknown) do
            if entry.slot.src == "" or by_image == 0 then
                local item = NPC.GetItemByIndex(hero, entry.index)
                local toggle = item and panel.item_toggle[Ability.GetName(item)] or nil
                if toggle then
                    by_slot = by_slot + 1
                    local slot = entry.slot
                    cells[#cells + 1] = { toggle = toggle, x = slot.x, y = slot.y, w = slot.w, h = slot.h, icon = false }
                end
            end
        end
        if neutral then
            local shown, visible = pcall(neutral.IsVisible, neutral)
            local toggle = shown and visible and neutral_toggle(hero) or nil
            if toggle then
                local has_button, button = pcall(neutral.FindChildTraverse, neutral, HUD_BUTTON)
                local target = has_button and button or neutral
                local x, y, w, h = panel_rect(target, screen, false)
                if not x then x, y, w, h = panel_rect(target, screen, true) end
                if x and y and w and h then
                    cells[#cells + 1] = { toggle = toggle, x = x, y = y, w = w, h = h, icon = false }
                    has_neutral = 1
                end
            end
        end
        return cells, string.format("HUD, by image %d, by slot %d, neutral %d", by_image, by_slot, has_neutral)
    end

    ---Рисует метки ВКЛ/ВЫКЛ на слотах предметов комбо и запоминает их прямоугольники для клика.
    ---@param hero CHero
    ---@param player CPlayer
    ---@param text table<string, string>
    function panel.draw_items(hero, player, text)
        local screen = Render.ScreenSize()
        if panel.frame - panel.item_frame >= PANEL_REFRESH then
            panel.item_frame = panel.frame
            local cells, how = item_cells(hero, player, screen)
            panel.item_cells = cells or {}
            local key = "items: " .. how
            if not panel.logged[key] then
                panel.logged[key] = true
                local first = panel.item_cells[1]
                log_line(string.format("%s, marks %d%s, screen %.0fx%.0f", key, #panel.item_cells,
                    first and string.format(", first %.0f,%.0f %.0fx%.0f", first.x, first.y, first.w, first.h) or "", screen.x, screen.y))
            end
        end
        local font_size = math.max(9, math.floor(11 * ui.pn_scale:Get() / 100))
        local shift = ui.pn_item_offset:Get()
        ---@type PanelMark?
        local hover = nil
        for _, cell in ipairs(panel.item_cells) do
            -- у верхнего края слота, внутри него: над нижним рядом места нет — там верхний ряд предметов
            local mark, hovered = draw_mark(cell.toggle, text, font_size, cell.x, cell.w, math.floor(cell.y + 1 + shift), 0.5, 6, 4)
            if hovered then hover = mark end
        end
        if hover then mark_tip(hover, text, screen) end
    end
end

function script.OnDraw()
    panel.frame = panel.frame + 1
    if #panel.marks > 0 then panel.marks = {} end      -- метки живут один кадр: не нарисованы — клика по ним нет
    local hero = state.hero
    if not hero or not ui.enabled:Get() then return end
    local text = TEXT[lang]

    -- версия 1.4: кулдауны брюлингов и индикатор режима побега
    if ui.ov_cooldowns:Get() and #state.brewlings > 0 then
        guarded("cooldown_overlay", draw_cooldowns)
    end
    if state.escape_on then
        draw_text_centered(text.escape, Vec2(Render.ScreenSize().x / 2, 170), 20, COLOR_TARGET)
    end
    -- версия 1.8: кто отдал последний приказ
    if ui.ov_source:Get() then
        guarded("order_source_draw", draw_source, text)
    end
    -- версия 1.9: порядок комбо поменяли — 4 секунды показываем новый
    if GameRules.GetGameTime() < state.order_notice then
        local names = {}
        for i, id in ipairs(state.order) do names[i] = STEPS.names[lang][id] or id end
        draw_text_centered(text.combo_order .. table.concat(names, " > "), Vec2(Render.ScreenSize().x / 2, ui.ov_source_y:Get() + 46), 16, COLOR_TEXT)
    end
    -- версия 1.11: авто-стойку переключили клавишей
    if GameRules.GetGameTime() < state.stance_notice then
        draw_text_centered(allowed(AB.brawler) and text.stance_on or text.stance_off,
            Vec2(Render.ScreenSize().x / 2, ui.ov_source_y:Get() + 68), 18, COLOR_TEXT)
    end

    if Entity.IsAlive(hero) and not state.split_active then
        local hero_pos = Entity.GetAbsOrigin(hero)
        -- радиус Thunder Clap: зелёный, когда способность готова
        if ui.ov_clap:Get() then
            local ready = ready_ability(hero, AB.clap) ~= nil
            draw_world_circle(hero_pos, ui.clap_radius:Get(), ready and COLOR_RING_READY or COLOR_RING)
        end
        local screen, visible = Render.WorldToScreen(hero_pos)
        if visible then
            -- текущая стойка под героем
            if ui.ov_stance:Get() then
                local brawler = NPC.GetAbility(hero, AB.brawler)
                if brawler and Ability.GetLevel(brawler) > 0 then
                    ---@cast brawler CDrunkenBrawler
                    local view = STANCE_VIEW[DrunkenBrawler.GetState(brawler)]
                    if view then
                        draw_text_centered(text[view.key], Vec2(screen.x, screen.y + 28), 16, view.color)
                    end
                end
            end
            -- подсказка, если клавиша комбо не назначена
            local key = ui.key:Get()
            if key == Enum.ButtonCode.BUTTON_CODE_INVALID or key == Enum.ButtonCode.KEY_NONE then
                draw_text_centered(text.set_key, Vec2(screen.x, screen.y + 48), 13, COLOR_TEXT)
            end
        end
    end

    -- таймер Primal Split над первым брюлингом
    local first = state.brewlings[1]
    if ui.ov_timer:Get() and state.split_active and first and npc_valid(first.npc) then
        local left = state.split_end - GameRules.GetGameTime()
        if left > 0 then
            local pos = Entity.GetAbsOrigin(first.npc)
            pos.z = pos.z + NPC.GetHealthBarOffset(first.npc, true)
            local screen, visible = Render.WorldToScreen(pos)
            if not visible then
                screen = Vec2(Render.ScreenSize().x / 2, 140)
            end
            draw_text_centered(string.format(text.split, left), Vec2(screen.x, screen.y - 46), 18, COLOR_TEXT)
        end
    end

    -- маркер цели
    local target = state.target
    if ui.ov_target:Get() and target and is_valid_target(target) then
        local screen, visible = Render.WorldToScreen(Entity.GetAbsOrigin(target))
        if visible then
            Render.Circle(screen, 22, COLOR_TARGET, 2.0, 0.0, 1.0, false, 32)
            local name = Engine.GetDisplayNameByUnitName(NPC.GetUnitName(target)) or text.target
            draw_text_centered(name, Vec2(screen.x, screen.y + 26), 14, COLOR_TARGET)
        end
    end

    -- версия 1.7: метки переключателей на панели способностей (поверх остального)
    if ui.pn_mode:Get() ~= 0 then
        local player = Players.GetLocal()
        if player then guarded("ability_panel", draw_panel, hero, player, text) end
    end
    -- версия 1.19: метки на предметах инвентаря героя (во время Primal Split героя на поле нет)
    if ui.pn_items:Get() and not state.split_active and panel.draw_items then
        local player = Players.GetLocal()
        if player then guarded("item_panel", panel.draw_items, hero, player, text) end
    end
end

---Клик левой кнопкой по метке переключателя: переключаем и игре событие не отдаём (иначе под меткой сработал бы
---обычный клик по миру). Любое другое событие пропускаем дальше. Метки существуют только пока их рисует OnDraw.
function script.OnKeyEvent(data)
    if type(data) ~= "table" or data.key ~= Enum.ButtonCode.KEY_MOUSE1
        or data.event ~= Enum.EKeyEvent.EKeyEvent_KEY_DOWN then
        return true
    end
    if #panel.marks == 0 or not ui.enabled:Get() or not ui.pn_click:Get() then return true end
    -- guarded после ошибки модуля возвращает false: сравниваем с true, чтобы сломанный модуль не глотал клики
    if guarded("ability_panel", panel_click, "event") == true then return false end
    return true
end

--#endregion

function script.OnGameEnd()
    reset_state()
    ring.cell_x, ring.cell_y, ring.radius = math.huge, math.huge, -1
    panel.list, panel.cells, panel.marks, panel.logged = nil, {}, {}, {}
    panel.lookup_frame, panel.layout_frame, panel.click_frame = -1000, -1000, -1000
    panel.inv, panel.inv_lookup, panel.item_frame, panel.item_cells, panel.src_cache = nil, -1000, -1000, {}, {}
end

return script
