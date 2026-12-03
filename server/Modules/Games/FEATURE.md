# الألعاب

## بتعمل إيه
- **كتالوج الألعاب** (`all_games`): الأدمن بيستورد الألعاب من JSON (رابط أو لصق) أو بيضيفها بإيده، وكل لعبة ليها اسم عربي وإنجليزي وصورة ورابط (عادي / نص شاشة / HD) ونوع (`TYPE_UTD_GAMES = 3` هو الوحيد: اللي التطبيق بيفتحه، واستيراد JSON بيرفض أي نوع غيره) ووضع العرض (`screen_mode`: نص شاشة / كاملة / HD) وحالة تفعيل. التطبيق بيقرا الكتالوج من `GET api/all-games1/v2/catalogue` (تاب الألعاب)، وبيعدّ اللعب بـ`POST api/all-games1/update-game`. **وضع الميني ألعاب** (قرار المالك 11-23): اللعبة اللي بتتفتح فوق شاشة تانية بتتلعب في شيت من تحت (أكتر من نص الشاشة بشوية، 60–65%) والشاشة اللي فوقها باينة وشغالة؛ رابطها `mini_url` في الكتالوج (رابط نص الشاشة أو الـHD حسب `screen_mode`)، و«شاشة كاملة» (`screen_mode = 1`) هي الاستثناء اللي بيفتح صفحة كاملة. تاب الألعاب نفسه بيفتح اللعبة صفحة كاملة برابط `url`.
- **مين يشوف الألعاب** (`GamesVisibility`): المستخدم يشوفها لو هو مضيف، أو صاحب/وكيل وكالة شحن، أو مضيف في وكالة شحن، أو شحن عدد كوينز (`games_min_recharge`) أو أكتر، أو عنده VIP، أو مستوى مرسله `games_min_level` (الافتراضي 10، و0 يقفل الشرط)؛ ومفتاح الأدمن على المستخدم نفسه (`users.can_play`: 2 دايمًا، 3 أبدًا) بيغلب القاعدة. النتيجة بتروح التطبيق في `game_available` (رد me) و`can_play` (كارت المستخدم): الميزة هي اللي بتضيفهم عن طريق `UserPayload::extend` للشاشتين `my_data` و`show_user`.
- **اللاعبين الآن:** `GET api/users/play` (المستخدمين الأونلاين اللي في لعبة دلوقتي)، و`GET api/users/stop-play` (المستخدم يطلع من اللعبة). الاتنين في `PlayController`.
- **سجل اللعب** (`coin_game_users`): صف لكل جولة (ربح/خسارة بالكوينز وربح التطبيق)، بتكتبه إضافة المزوّد. الميزة بتأرشفه يوميًا (`coin_game:archive`) وبتجمّعه (`coin-game:aggregate`)، وعنها تقارير اللاعبين في اللوحة.
- **لوحة الأدمن:** «Games» فيها All Games (الكتالوج + استيراد JSON) وGame Conditions (شروط ظهور الألعاب) وPlayer Reports (تقارير اللاعبين اليومية والتفصيلية وطلبات الجولة).
- **مصدر للترتيب والأرباح:** أكبر 3 رابحين النهارده (`GameTopGamers`)، وجدول `coin_game_users` مسجّل في `ProfitSources` كمصدر ربح تطبيق اسمه `game`.

## إضافاتها
- **`games_utd` — ألعاب UTD Games بالكوينز** (`Modules/GamesUtd`): كل اللي بيخلّي اللعبة تتلعب بكوينز فعلًا: نداءات المزوّد على المحفظة (`leader-cc-game/*`)، وإعدادات المزوّد من اللوحة، وجدول الأوردرات المعالَجة. من غيرها الميزة بتعرض الكتالوج بس، من غير أي لعبة تتفتح.

## بتعتمد على إيه
المستخدمين (`users`: `can_play`, `sender_level`, `total_charge_coins`, `game_id`, `agency_id`, `type_user`)، ومنافذ البيس: `AgencyDirectory` و`ChargeAgencyGrants` (الوكالات)، وعلاقة `haveVip` (الـVIP، Null من غير ميزة الـVIP)، و`ProfitSources`، و`RankingFeed`. **مفيش كلاس من ميزة تانية** (الـRanking ولا الـLevels ولا الوكالات)؛ الـRanking هو اللي بيقرا جداول الألعاب ويبني الترتيب.

## الربط بالبيس
- **اللي الميزة بتسجّله في أماكن البيس الفاضية:** `UserPayload::extend` (`game_available` في `my_data`، `can_play` في `show_user`)، وخانة «يقدر يلعب» في فورم المستخدمين والمضيفين (`PanelSlots` المكان `users.form_field`، الشاشتين `shared-users` و`agency-users`)، وأرقام الألعاب في إحصائيات المستخدم باللوحة (`UserStatisticParts`: صفّين في الإجماليات وكارتين). نداء الميزات `games.top_gamers` (بلا وسائط) بيرجّع أكبر 3 رابحين النهارده: مصفوفة صفوف `[id, user:{id,uid,name,image}]` (بلوك أفاتار الرئيسية)؛ اللي بيسأل بيرد `[]` لو الميزة مش موجودة. ومنفذ `GameTopGamers` بيرجّع نفس البيانات. من غير الميزة المفاتيح والخانة والأرقام مش موجودة.
- **علاقات:** `User::nowGame`, `User::coinGameUser` بتتسجّل من الـprovider (`resolveRelationUsing`)، والبيس مابيناديهاش بالاسم.
- **راوتات:** `Routes/api.php` (تحت `api`، مقفولة بـ`appFeatureEnable:games` ما عدا `users/stop-play`)، و`Routes/web.php` (`/coin-game-archive-report` للأدمن).
- **أوامر وجدولة:** `coin_game:archive` و`coin-game:aggregate` يوميًا 07:00 (من الـprovider)، و`aggregate:old-coin-game-users` يدوي.
- **اللوحة (feature.json):** `panel_screens` (`all-games`, `games-access-settings`, `coin-game-users-reports` + نسخة المعاينة)، `panel_menu` (قسم Games بعد Families)، `panel_permissions` (14 صلاحية legacy). ميجريشن `2026_10_20_100000` بتسجّل الصفوف الموجودة على السيرفرات القديمة كصفوف الميزة (تسجيل بس)، و`2026_10_20_110000` بتظبط صف `app_features`: مقفول على تركيب جديد، ومفتوح لو السيرفر عنده ألعاب.
- **observer:** `CoinGameUserObserver` (مسح الكاش) من الـprovider.

## الملفات
- `Modules/Games/**`: Entities (`AllGame`, `CoinGameUser`, `CoinGameUserAll`, `CoinGameUserArchive`, `CoinGameUserAggregated`, `CoinGameUserDailyAggregated`)، Http (`AllGameController`, `PlayController`, `CoinGameArchiveReportController`, `Web/*` للوحة، `Resources/*`)، Services (`GamesVisibility`, `AllGameService`, `CoinGameUserService`, `EloquentUserGameStats`)، Repositories، Observers، Console، Support (`CoinGameProfitSource`, `TopGamers`)، `Resources/views` (`games::`)، `Database/Migrations` (القديمة + `2026_10_21_100000_drop_the_dead_games_tables`).
- جداول: `all_games`, `coin_game_users` (+ `_archive`, `_daily_aggregated`). (جداول الألعاب القديمة `games` و`user_game_challanges` و`game_wallets` و`game_charge_histories` اتمسحت في 1.2.0، وليها نسخ `_backup_20261021` لو كان فيها صفوف.) إعدادات: `games_min_recharge`, `games_min_level`.
- تطبيق: `lib/src/features/games/**` (الأم) و`lib/src/features/games_utd/**` (الإضافة).
- تستات: `tests/Feature/Games/*`, `tests/Feature/Migrations/SeedGamesAppFeatureRowTest`, `tests/Feature/Regression/GameTypeIsLaunchableTest`, `tests/Feature/Admin/AllGamesGridImageUrlTest`.

## إزاي تتشال
1. `php artisan feature:remove games --apply`: بيشيل الإضافة معاها، والراوتات والمنيو والشاشات بتختفي.
2. الجداول وكل الصفوف وسجل اللعب بيفضلوا زي ما هم.
3. جولة لعب شغّالة وقت الإزالة بتتقفل من المزوّد؛ شيل الميزة بعد ما تخلص.

## اتشال في الفصل (كود ميت)
`InteractiveGameController` وراوتات `interactive-game/*` (قرار المالك: الألعاب التفاعلية)، وموديل `Game` القديم، وتاب «تعارف» (متصل) من التطبيق. وفي 1.2.0: ميثودات الـAPI اللي ماكانش ليها راوت في `AllGameController`، وأمرين `game:user-calc*` وملفاتهم، و`AllGameObserver`، وتسعة جداول ميتة.

## يتراجع وقت التركيب
- **قطع الشاشات الأساسية اتحوّلت لـslots (`App\Admin\Support\PanelSlots`):** تاب «Game» في الداشبورد (`dashboard.tab`، وجسمه `games::dashboard.game_tab` ونهايات `statistics/game-*` في `AllStatisticController` بتقرا الجداول بالاسم)، وتاب «Games» في Coin Reports (`coin_report.tab`: الجريد والإجماليات في `Services/CoinReportGames`)، وخيار «Game» في الشاشة الافتراضية (`default_screen.option`)، وكارت إعدادات المزوّد (`settings.third_party`، تسجّله الإضافة `games_utd`، والـview بقى في الإضافة `games_utd::admin.settings.game`). من غير الميزة الشاشات هي نفسها بلا القطع دي.
- **عمود `users.game_id`** وميجريشناتهم (`2024_04_16_083214` و`2024_05_09_090120` و`2024_05_29_113154`) في البيس.
- **ملفات الترجمة `coin_game.php`** ×6 في `resources/lang`، واستثناءات الصيانة بتاعة مسارات المزوّد في `PreventRequestsDuringMaintenance`.
- **صلاحيات `game-settings` الخمس** باقية (الشاشة اتشالت، والصفوف في السيرفرات).
- **تاب «تعارف»:** نهايات السيرفر (`profile/users`, `profile/liked`, `profile/ignored` في `ProfileController`، وجدولي likes/ignores) ما بقاش التطبيق بيناديهم؛ الحذف عند صاحب البروفايل.

## قيم مخزّنة محتاجة قراية
- `games_min_recharge` و`games_min_level` في `configs`: الشاشة بتحفظهم، والكود بيقراهم بـ`Common::getConfig` (كاش). تغيير مباشر في القاعدة مش بيظهر لحد ما الكاش يتمسح.

## للمطورين
**الخلاصة بصراحة:** الألعاب بتقدّم للغير **منافذ في السيرفر** (مين يشوف الألعاب، أكبر الرابحين، إحصائيات اللاعب) و**مصدر ربح** و**مدخل واحد للتطبيق** (فتح لعبة). مفيش حاجة تانية تتنادى من ميزة تانية، ومايتنادّاش أي كلاس جوه `Modules/Games` مباشرة.

### 1) استخدم الميزة من ميزتك
كلها في البيس (`App\Contracts\*`) والميزة بتربط التنفيذ من `GamesServiceProvider::register()`؛ من غيرها البيس بيربط Null.

| المنفذ | بيجاوب إيه | من غير الميزة (Null) |
|---|---|---|
| `GameTopGamers::topGamers()` | أكبر 3 رابحين النهارده (صفوف جاهزة لبلوك الرئيسية) | `[]` |

- جيبه من الـcontainer: `app(\Modules\Games\Ports\GameTopGamers::class)`؛ دايمًا متربط. القاعدة نفسها (`GamesVisibility`) جوّه الميزة: لو ميزتك عايزة تعرف إن المستخدم بيشوف الألعاب اقرا `game_available` من رد me، ماتستورد الكلاس.
- **ماتربطش تنفيذ تاني** على نفس المنفذ، وماتقراش `coin_game_users` ولا علاقة `User::coinGameUser` مباشرة.
- **مصدر ربح:** لو ميزتك بتحتاج ربح التطبيق من الألعاب اسأل `ProfitSources` (المصدر `game`)؛ ماتقراش `coin_game_users.app_profit_coins` بنفسك.
- **اقرا بالـport مش بالجدول.** `all_games` و`coin_game_users*` ملك الميزة؛ لو لازم تقرا جدول بالاسم احرسه بـ`Schema::hasTable`.
- **رهانات الألعاب بالاسم (`FeatureCalls`، 11-23 لفعالية Game welfare):** اسأل بـ`FeatureCalls::call(name, default, ...args)` ومن غير ما تقرا الجداول:

| الاسم | الوسائط | بيرجّع | من غير الميزة |
|---|---|---|---|
| `games.bet_total` | `int $userId, CarbonInterface $from, CarbonInterface $to` | `int`: مجموع `coins` لرهانات المستخدم (`coin_game_users.type = 0`) في النافذة | `0` |
| `games.bettors_over` | `CarbonInterface $from, CarbonInterface $to, int $min, int $afterUserId, int $limit` | `array<int,int>`: `userId => المجموع` للي رهاناتهم `>= $min`، بالـid بعد `$afterUserId`، `$limit` بالكتير، مرتّبين بالـid (الصفحة الجاية: ابعت آخر id) | `[]` |

  - **الرهان بس:** الكسب (`type = 1`) مابيتحسبش.
  - **النافذة:** `$from` داخلة و`$to` لأ، بأي توقيت (بتتحوّل لتوقيت التطبيق اللي `created_at` مكتوب بيه). يوم UTC+3 = من 21:00Z لـ21:00Z.
  - **اليوم الحالي والأرشيف مع بعض في استعلام واحد:** `coin_game:archive` بينقل أمس (UTC) لـ`coin_game_users_archive` الساعة 07:00 في transaction، ويوم UTC+3 بيتقسم على يومين UTC. الاستعلام الواحد بيشوف snapshot واحدة، فالصف اللي بيتنقل مابيتحسبش مرتين ومابيضيعش.
  - **الأداء:** `games.bet_total` قراية واحدة على فهرس `(user_id, created_at)` بحد 5 ثواني. `games.bettors_over` تجميع على النافذة كلها لكل صفحة بحد 60 ثانية، فشغّلها في أمر في الخلفية برّه الذروة، مش في request. لو الوقت خلص بيرمي exception، واللي بينادي يعيد المحاولة.
- **صور الألعاب المفعّلة بالاسم (`games.enabled_icons`، 11-24، لهيرو Game welfare):** `FeatureCalls::call('games.enabled_icons', [], $limit)` بترجّع `list<array{id:int, name:string, icon:string, order:int}>`. ده أول `$limit` لعبة (الافتراضي 8، والحد الأقصى 50) مرتبين بترتيب الكتالوج (الـid، لأن اللوحة مفيهاش عمود ترتيب)، و`order` من 1.
  - **مين بيظهر:** اللعبة اللي صفحة الألعاب بتعرضها (مفعّلة وليها رابط) ويكون ليها صورة.
  - **الاسم والصورة:** الاسم بلغة القارئ (`Translated::many`)، والصورة برابطها زي ما البيس بيقدّمها (`getImagePath`: الـCDN، أو `/storage/...` على نفس السيرفر).
  - **الأداء:** قراية واحدة لـ`all_games` وواحدة لترجمة الأسماء، وبعدها كاش 10 دقايق لكل لغة وحجم. أي حفظ أو مسح للعبة بيسقّط كل النسخ المتكيّشة مرة واحدة. تعديل الاسم من شاشة الترجمة بيظهر خلال 10 دقايق.
  - **من غير الميزة:** القيمة الافتراضية اللي بتبعتها انت (`[]`).
- **راوتات التطبيق:** `GET api/all-games1/v2/catalogue`, `POST api/all-games1/update-game`, `GET api/users/play`, `GET api/users/stop-play`.


**في التطبيق (Dart):** `GameLaunchers` (`lib/src/core/base/game_launcher.dart`) بيفتح لعبة من أي مكان:
```dart
if (GameLaunchers.available) {
  GameLaunchers.current.launch(context, GameLaunch(url: url, gameId: gameId));
}
```
لو الإضافة `games_utd` مش متركّبة `GameLaunchers.available` بـ`false` فماترسمش زرار لعبة. شرط الظهور هو `game_available` اللي في رد me.

### 2) الأحداث والأماكن (events / slots)
- **أحداث بتطلع من الميزة:** مفيش (حدث `game.win.event` بتطلّعه الإضافة `games_utd`). **بتسمع:** مفيش.
- **Panel slots في اللوحة اللي الميزة بتسجّل فيها** (والشاشات الأساسية بتسأل `PanelSlots` عنها، فأي ميزة تقدر تسجّل في نفس الأسماء): `dashboard.tab`، و`coin_report.tab` (تاب في تقرير الكوينز)، و`default_screen.option` (خيار في الشاشة الافتراضية للتطبيق).
- **Slots في التطبيق اللي الأم بتسجّلها:** `homeActions` (زرار الألعاب العايم)، `navTabs` (تاب الألعاب)، `profileMenuEntries` (عنصر «الألعاب» في منيو «أنا» وبيفتح صفحة الألعاب)، ومعالج الحدث اللحظي `status-user` (علم `game_available`).

### 3) اعمل إضافة جوّه الميزة دي
الإضافة الحقيقية الموجودة: **`games_utd`** (`Modules/GamesUtd`). شكل `feature.json` بتاعها:
```json
{
  "contract": "2.1",
  "slug": "games_utd",
  "kind": "addon",
  "parent": "games",
  "app_switch": "games_utd",
  "requires": ["base:users@1", "games@^1"],
  "namespace": "Modules\\GamesUtd",
  "slots": {
    "routes": {"provider_callbacks": {"file": "Routes/leader-cc-game.php"}},
    "data": {"tables": ["game_provider_settings", "game_processed_orders"], "reads": ["all_games", "coin_game_users", "users.coin_balance"]}
  }
}
```
(مقتطف؛ الملف الكامل في `Modules/GamesUtd/feature.json`.)
- **الملفات:** `Modules/<X>/module.json` و`feature.json` و`FEATURE.md` و`market/listing.json` (فيه `"kind": "addon"` و`"addon_of": ["games"]` و`"requires": ["games"]`) و`Providers/<X>ServiceProvider.php`. الإضافة بتسجّل نفسها من الـprovider بتاعها وبتربط المنافذ اللي البيس بيسأل عنها (`GameProviderSettingsSaver` و`GameProviderStatus` في حالة `games_utd`). الراوتات اللي لازم تتحمّل بدري بتتحمّل من `RouteServiceProvider` بشرط `Module::isEnabled`.
- **اللي تستخدمه من الأم:** كتالوج `all_games` وسجل اللعب (عن طريق المنافذ)، وماتستوردش كلاس من `Modules/Games` مباشرة.
- **التطبيق:** سطر في `tools/features.yaml` من نوع `games_utd: {enabled: true, paths: [features/games_utd], components: [...], of: games}` وموديول `GamesUtdModule` بيسجّل `GameLaunchers.provide(...)`، وبعدها `python tools/apply_features.py`.
- **التركيب والشيل (سيرفر):** `php artisan feature:install games_utd --apply` ثم `php artisan feature:open games_utd`، والشيل `php artisan feature:remove games_utd --apply` (الأم `games` لازم تكون متركّبة).
- **ملاحظة:** أي تعديل في `.php` أو `.json` جوه الموديول بيبوّظ توقيع الكتالوج: `php artisan feature:catalogue games --sign` آخر خطوة.

### 4) الإعدادات والصلاحيات والمنيو
- **تثبيت الميزة نفسها:** `php artisan feature:install games --apply` (من غير `--apply` dry-run). بيزرع المنيو والصلاحيات وصف التحكم **مقفول**؛ تفتحه بـ`php artisan feature:open games`. الإزالة: `php artisan feature:remove games --apply` (الجداول والسجل بيفضلوا، والمنيو والراوتات بتختفي). اعتماداتها: `base:users@1` بس.
- **مفاتيح الإعدادات:** `games_min_recharge` (أقل شحن يفتح الألعاب) و`games_min_level` (أقل مستوى مرسل، الافتراضي 10 و0 يقفل الشرط) في جدول `configs`، بتتحفظ من شاشة Game Conditions وبتتقرا بـ`Common::getConfig` (كاش: تغيير مباشر في القاعدة مش بيظهر لحد ما الكاش يتمسح). ومفتاح المستخدم نفسه `users.can_play` (2 دايمًا، 3 أبدًا) بيغلب القاعدة.
- **الصلاحيات (14 legacy، فئة Games، للـadmin):** `browse-games`, `create-games`, `edit-games`, `delete-games`, `show-games`, `browse-games-access-settings`, `edit-games-access-settings`, `browse-coin-game-users-report`, `details-switch-coin-game-users-report`, و`browse/create/edit/delete/show-game-settings`.
- **المنيو:** قسم «Games» (أيقونة `fa-gamepad`، بعد Families) فيه All Games (`all-games`) وGames Settings (`games-access-settings`، آخر بند في القسم) وPlayer Reports (`coin-game-users-reports`).

## قاعدة ظهور الألعاب (11-08) وشروطها
- **القاعدة:** الألعاب مخفية افتراضيًا، وتفتح للمستخدم **للأبد** أول مرة يحقق فيها أي شرط مسجّل (جدول `f_games__unlocks`: مستخدم واحد = صف واحد، فيه الشرط الأول والوقت). لو الشرط راح بعد كده (VIP خلص) الألعاب تفضل ظاهرة. `users.can_play` = 2 يظهرها دايمًا و3 يخفيها دايمًا حتى لو فتحت قبل كده.
- **الألعاب مابتسمّيش أي ميزة:** كل ميزة متركبة تسجّل شرطها في المكان `games.unlock_conditions`، والألعاب بتلف على المسجّل بس (`Modules/Games/Support/UnlockConditions`). ميزة مش متركبة (أو مقفولة) شرطها مايظهرش في الصفحة ومايفتحش حاجة. لحد ما الميزات تسجّل شروطها، اللي بيفتح الألعاب هو `can_play` بس.
- **شكل التسجيل (من `boot()` الميزة صاحبة الشرط):**
```php
\Modules\Games\Support\UnlockConditions::register('vip', 'vip', [   // (مفتاح الشرط، slug الميزة صاحبته)
    'label' => 'Has a VIP level',                 // مفتاح ترجمة في ملف لغة الميزة صاحبة الشرط: اسم الشرط
    'hint'  => 'A user with any VIP level sees the games.',   // مفتاح ترجمة: الجملة تحته (اختياري)
    'check' => fn (int $userId, ?int $threshold): bool => ...,   // true لو المستخدم محقق الشرط دلوقتي
    'threshold' => ['config' => 'games_min_level', 'default' => 10, 'label' => '...', 'hint' => '...', 'min' => 0],   // اختياري: رقم الأدمن بيظبطه (اسم صف configs ثابت)
    'order' => 100,                               // اختياري: ترتيبه في الصفحة
]);
```
- كل شرط ليه مفتاح تشغيل/إيقاف في صفحة «شروط ظهور الألعاب» (صف configs اسمه `games_unlock_<key>_enabled`، شغّال لحد ما يتقفل) والرقم لو معلن. الفحص بيحصل لما `game_available` بيتحسب (my_data/show_user)، فالفتح بيتسجل أول طلب بعد تحقق الشرط.
- **شروط مستنية (11-08):** شروط الوكالات (مضيف وكالة، صاحب/وكيل وكالة شحن، مضيف وكالة شحن) مش متسجلة دلوقتي لأن الوكالات مقفولة، وهيسجلها أحمد الشامي لما تتفتح؛ وشرط المستوى عند بلال (تسجيله في فرعه)، وVIP عند مقلد، والشحن عند وليد. لحد ما يتسجلوا الألعاب بتفتح بـ`can_play=2` بس.
- **عزل الأخطاء:** شرط بيرمي exception معناه إنه ما فتحش (بيتسجل في اللوج `games unlock condition failed`)، وباقي الشروط بتكمل. بطاقة مستخدم تاني (`show_user`) بتقرا بس ومابتكتبش صف فتح؛ الكتابة بس في `my_data` بتاع صاحب الحساب. `can_play=3` بيخفي لكن لو الشرط متحقق بيتسجل الفتح (مقصود، وبيظهر لو الأدمن رفع الإخفاء).
- **للمستخدمين القدام:** `php artisan games:unlock-backfill --dry-run` ثم من غير `--dry-run`، مرة واحدة بعد ما الميزات تسجّل شروطها (مايفتحش حاجة مفتوحة أصلًا).
- **صفحتين في القسم:** «شروط ظهور الألعاب» (`games-access-settings`، صلاحيات `browse/edit-games-access-settings`) و«إعدادات الألعاب» (`game-settings`، صلاحيات `browse/edit-game-settings`، آخر بند). أرقام «إعدادات الألعاب» بتتسجّل في المكان `games.settings_field` (`Modules/Games/Support/SettingFields`)؛ شريط الألعاب (أقل مكسب يظهر فيه، الصف `game_map_win_coins`) بتسجّله `games_utd`.


## سجل التغييرات
- **1.2.1 (2026-10-21):** أرقام تاب «الألعاب» في الداشبورد (`statistics/game-summary` و`game-top-games` و`game-top-users`) بقت بتتسجّل من provider الميزة كفتحة `dashboard.card` وبتتجاوب من `Services/GamesDashboardCards`، فالسيرفر من غير الألعاب مابيلمسش جدول ألعاب.
- **1.2.0 (2026-10-21):** فصل نضيف: الميزة مابقتش تسمّي أي ميزة تانية (منافذ `AgencyDirectory` و`ChargeAgencyGrants` بدل الوكالات، وبلوك أكبر الرابحين من غير Ranking، وترتيب الألعاب يبنيه الـRanking بنفسه)، واتشال الكود الميت (ميثودات من غير راوت وأمرين مخزّنين) وتسعة جداول ميتة.
- **1.1.0 (فصل الدفعة 3):** الميزة بقت موديول كامل: الكيانات والكنترولرز والخدمات والـobservers والأوامر والتقارير والشاشات والمنيو والصلاحيات والميجريشن (51 قديمة + 2) جوه `Modules/Games`، والجانب الخاص بالمزوّد بقى إضافة `games_utd`. منفذ جديد `UserGameStats` بدل ما البيس يسمّي الألعاب، وعلاقات `User::nowGame` و`User::coinGameUser` بتتسجّل من الـprovider. الراوتات الجديدة نفس الـuri والـmiddleware. اتشال `InteractiveGameController` (`interactive-game/*`، ما كانش في التطبيق) وتاب «تعارف».
- **1.0.0:** الـprovider وملفات الراوتات والمانيفست (G1).
