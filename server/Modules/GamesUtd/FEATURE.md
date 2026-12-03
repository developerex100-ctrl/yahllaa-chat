# ألعاب UTD Games بالكوينز (ميزة لوحدها)

## بتعمل إيه
- **المزوّد:** Quantum Nexus (هو نفسه LeaderCC، وعلشان كده أسامي الكود `leader-cc-game` و`LeaderCCgameController` و`VerifyLeaderCCMiddleWare`). اسمه بيظهر في كارت الإعدادات وفي عمود النوع في كتالوج الألعاب، ومفيش مزوّد تاني دلوقتي.
- **نداءات المزوّد على المحفظة** للعبة الفردية: `POST leader-cc-game/get-user-info` (بيانات اللاعب ونسبته `water`)، `POST leader-cc-game/change-balance` (الخصم والربح، وبيطلّع بانر الفوز الكبير `game.win.event` للتطبيق)، `POST leader-cc-game/make-up-orders` (تعويض أوردرات فاتت). متركّبين تحت `/api` وعلى المسار العاري `/leader-cc-game/*` (المزوّد بينادي الاتنين)، بتوقيع إجباري (`verify.game.signature`) وسقف 6000 نداء في الدقيقة، ومفتاح تكرار الأوردر في `game_processed_orders` (نفس الأوردر مرتين = رد واحد).
- **إعدادات المزوّد من اللوحة:** كارت المزوّد في صفحة الإعدادات بيحفظ في `game_provider_settings` (`POST admin/game-provider-setting`): `app_key` مشفّر والتفعيل (واسم المزوّد). المفتاح مابيتعرضش تاني في الواجهة (مفتاح فاضي = يفضل القديم).
- **علامة على كل كسب (2.1.14):** كل كسب بيدفعه المزوّد (`change-balance` نوع 2 و`make-up-orders`) بيتسجّل في `f_games_utd__game_win_marks` في نفس معاملة قفل الأوردر: اللاعب والأوردر واللعبة والجولة و`rewardType` والمبلغ، و«مطابق» لو للاعب نفسه رهان في نفس الجولة واللعبة (في `coin_game_users` أو في الأرشيف اليومي)، و«فوق الحد» لو المبلغ أكبر من حد التنبيه. الكسب من غير رهان بيتدفع زي الأول (التوثيق الرسمي فيه كسب من غير رهان: `rewardType` من 3 لـ6 و`make-up-orders` لرهان ماوصلناش) بس بيتعلّم، والرصيد والرد على المزوّد مابيتغيّروش، وفشل العلامة (savepoint) بيتسجّل ومايوقّعش الكسب. **الـsavepoint متجرّب على MySQL/MariaDB بس** (مش على PostgreSQL). صفحة **Games > Wins with no matching bet** (`unmatched-game-wins`، صلاحية `games_utd.browse-unmatched-wins`) بتعرض غير المطابق بفلتر التاريخ واللاعب والنوع والمبلغ، وفوق الحد فوق، 30 صف بقراية واحدة. حد التنبيه رقم في إعدادات الألعاب (`games_utd_unmatched_win_limit`، فاضي أو 0 = مفيش حد وده الافتراضي).
- **نسبة اللاعب:** `percentage_game_users` → `percentage_games` (الـ`water` في `get-user-info`).
- **اتشال في 2.0.0 (2026-10-21):** ألعاب المقاعد بالكامل (webhooks `api/webhook/*` وجداولها)؛ كانت 0 صف ومفيش نداء ولا منصة مفعّلاها. للرجوع لها: الكوميت `0102244e5`.

## إضافاتها
`games_world` (العالم الافتراضي، `parent: games_utd`). وهي مش معتمدة على `games` مباشرة.

## بتعتمد على إيه
- **ميزة لوحدها من 2.1.26 (مالهاش أب):** `games` (كتالوج `all_games` وسجل اللعب `coin_game_users` وشروط الظهور ونقاط ظهور الألعاب في التطبيق: الهوم والبروفايل وغيرهم) بقت **وحدة داخلية متشحنة جوه UTD Games** (`"bundles": ["games"]` في `feature.json`، وبتتحط في الـZIP تحت `bundled/games`). المشتري مايشوفهاش في الماركت ومايجيبهاش لوحده. الاعتماد عليها حقيقي (`requires: games@^1`) علشان الجداول، فلازم تتركّب معاها. ماتتغيّرش ولا بتتنقل داتا.
- ميزة Profile (`profile@^2`، مجانًا على الماركت): وحدة `games` الداخلية بتطلبها، فلازم تكون متركّبة.
- المحفظة (`CoinCredit` وخصم raw على `users.coin_balance` عن طريق `UserCoinLogHelper`)، وحدث البانر `App\Events\Ticker` من البيس (الوظيفة `BroadcastGameWin`). **مفيش اعتماد على ميزة تانية** (ولا أي ميزة تانية).

## الربط بالبيس
- **الراوتات بتتركّب من `RouteServiceProvider` مش من الـprovider:** `Routes/leader-cc-game.php` (مرتين: `api` والجذر) بيتحمّل من نفس مكانه في `app/Providers/RouteServiceProvider.php`، **قبل** `routes/web.php`، لأن الـprovider بتاع الموديول بيبوت بعد الـcallback ده فراوتاته كانت هتقع ورا الـcatch-all `/leader-cc-game/{any}` اللي بيرد 4005 ويغطّي نداءات المحفظة. من غير الموديول الملف مش موجود والـ`is_file` بيتخطّاه.
- **اسم الـmiddleware:** `verify.game.signature` بيتسجّل من الـprovider.
- **اللي الإضافة بتسجّله في أماكن البيس الفاضية:** كارت المزوّد في تاب الألعاب بصفحة Third Party (`PanelSlots` المكان `settings.third_party`، وأرقامه بتجيبها الإضافة نفسها بـview composer)، وسطر «كتالوج ألعاب من غير مزوّد مفعّل» في تقرير `appgo:watch-disk` (`WatchChecks` المفتاح `game_providers`). حفظ الكارت بيروح لشاشة الإضافة `game-provider-setting`، وقاعدة `SettingsGuard` (`ProviderFormRule`) بترفض حقول الكارت لو وصلت لحفظ الإعدادات العام (مفيش صف settings بمفتاح المزوّد)؛ البيس مابقاش يعرف المزوّد ولا بيحفظ بيانات له.
- **علاقة:** `User::gamePercentage` بتتسجّل من الـprovider.
- **Observer:** `GameProviderSettingObserver` (مسح الكاش).
- **اللوحة (feature.json):** شاشة `game-provider-setting` (حفظ الكارت، بتستعمل `edit-games`) وشاشة `unmatched-game-wins` (منيو تحت Games وصلاحية `games_utd.browse-unmatched-wins`).
- **صف المفتاح:** `app_features.games_utd`؛ ميجريشن `2026_10_20_100000` بتعمل الصف يتبع مفتاح `games` يوم إنشائه (مفتوح لو الألعاب مفتوحة، مقفول غير كده).
- **صيانة:** نداءات `leader-cc-game/*` مش مستثناة من وضع الصيانة عن قصد.

## الملفات
- `Modules/GamesUtd/**`: Entities (`GameProviderSetting`, `PercentageGame`, `PercentageGameUsers`)، Http (`LeaderCCgameController`, `Web/GameProviderSettingController`, `Middleware/VerifyLeaderCCMiddleWare`)، Jobs (`BroadcastGameWin`)، Services (`GameProviderSettingService`)، Support (`ProviderSettingsSaver`, `ProviderStatus`)، Observers، Routes، Database/Migrations (القديمة + `2026_10_21_100000_*` (شيل ألعاب المقاعد)).
- جداول: `f_games_utd__game_win_marks` (جديد), `game_provider_settings`, `game_processed_orders`, `percentage_games`, `percentage_game_users`. (النسخة الاحتياطية `game_provider_settings_backup_20261021` فيها قيم الأعمدة اللي اتشالت.)
- تطبيق: `lib/src/features/games_utd/**`.
- تستات: `tests/Feature/LeaderCcOrderIdempotency…`, `tests/Feature/Games/*`, `tests/Feature/LeaderCcGameRouteContractTest`.

## إزاي تتشال
1. `php artisan feature:remove games_utd --apply`.
2. **مسارات المزوّد `leader-cc-game/*` بتفضل بترد على المزوّد** برد الـcatch-all (`errorCode 4005`، وده بينبّه مراقبتهم بدل ما يبان إن المحفظة اشتغلت)؛ أي لعبة شغّالة وقت الإزالة مش هتقدر تسوّي. شيل الإضافة بعد ما الجولات تخلص (آخر 15 دقيقة من `game_processed_orders`).
3. الجداول والإعدادات المشفّرة والأسرار بتفضل. `games` (الوحدة الداخلية) بتفضل شغّالة بكتالوج الألعاب من غير ما تفتح لعبة.

## يتراجع وقت التركيب
- (اتحل 10-22) كارت إعدادات المزوّد بقى في الإضافة نفسها: `Resources/views/admin/settings/game.blade.php` (`games_utd::admin.settings.game`).
- **أكواد الرد 4004/4005** مرتبطة بتوقعات مراقبة المزوّد (يتراجع معاهم قبل أي تغيير).

## قيم مخزّنة محتاجة قراية
- صف المزوّد `utd` في `game_provider_settings`: `app_key` فاضي عند عميل = كل نداء 4005؛ ده شغل تشغيل مش كود.

## للمطورين
**الخلاصة بصراحة:** إضافة المزوّد مابتقدّمش port ولا حدث سيرفر للغير. هي **بتحط** كارتها وسطرها في أماكن البيس الفاضية وبتطلّع **حدث لحظي واحد** (`game.win.event`). اللي تقدر تعمله من ميزتك: **تسمع** البانر في التطبيق، و**تفتح لعبة** بـ`GameLaunchers`، و**تقرا** سجل اللعب بالمنفذ (من الأم).

### 1) استخدم الميزة من ميزتك
- **اللي الإضافة بتقدّمه للغير: مفيش port ولا فعل سيرفر.** بتحط كارتها في `settings.third_party` وسطرها في `WatchChecks`، وبس. **اقرا بالجدول ممنوع:** `game_provider_settings` فيها أسرار مشفّرة.
**في التطبيق (Dart):** الإضافة بتسجّل `GameLaunchers.provide(GamesLauncher())`، وأي ميزة تفتح لعبة من الأم:
```dart
if (GameLaunchers.available) {
  GameLaunchers.current.launch(context, GameLaunch(url: url, gameId: gameId));
}
```

### 2) الأحداث والأماكن (events / slots)
- **بتطلّع:** `game.win.event` على قناة `banner:games` (الفوز الكبير، لما الكسب `>= game_map_win_coins`). الـpayload: `messageContent` (`bannerType: game`, `uName`, `uImage`, `gImage`, `coins`, `speed`). ده حدث بث للتطبيق مش حدث سيرفر تسمعه. **بتسمع:** مفيش.
- **Slots التطبيق اللي الإضافة بتسجّلها:** `globalBanners` (بانر فوز الألعاب `game`)، و`realtimeEventHandlers` (`game.win.event`).
- **اللي تقدر تستخدمه:** `GameLaunchers.current.launch(...)` من وحدة `games` الداخلية، وتسجّل `globalBanners` / `realtimeEventHandlers` خاصتك بنفس الشكل. مفيش panel slots جديدة في اللوحة.

### 3) اعمل إضافة جوّه الميزة دي
`games_utd` ميزة (`"kind": "feature"`) من غير أب، وإضافتها الوحيدة `games_world` (`"parent": "games_utd"` و`"requires": ["games_utd@^2"]`، وفي التطبيق `of: games_utd`). لو عايز إضافة جوّه UTD Games، اتبع مثال `games_world` وخلّي الأب `games_utd` مش `games` (`games` وحدة داخلية مش للتعليق عليها بإضافات). التفاصيل الكاملة في قسم «للمطورين» في FEATURE.md بتاعة `games`.
- **تركيب وشيل:** `php artisan feature:install games_utd --apply` (وحدة `games` الداخلية بتتركّب معاها من الـZIP) ثم `php artisan feature:open games_utd`، والشيل `php artisan feature:remove games_utd --apply` (الجداول بتفضل، ووحدة `games` شغّالة).

### 4) الإعدادات والصلاحيات والمنيو
- **إعدادات المزوّد:** كارت في صفحة الإعدادات بيحفظ في `game_provider_settings` (`POST admin/game-provider-setting`): `app_key` (مشفّر) والتفعيل. مفتاح فاضي = يفضل القديم. `app_key` فاضي عند عميل = كل نداء 4005.
- **`game_map_win_coins`** (في `configs`، `Common::getConfig`): أقل كسب في الجولة يطلّع بانر الفوز الكبير، الافتراضي 10000. مفيش شاشة له في اللوحة.
- **الصلاحيات والمنيو:** مفيش صلاحيات ولا صفوف منيو جديدة. الكارت بيستعمل صلاحية `edit-games` من الأم، وشاشته `game-provider-setting` بس.

## سجل التغييرات
- **2.0.0 (2026-10-21):** فصل نضيف: اتشالت ألعاب المقاعد (كنترولر `NewLeaderCCGameController` و7 راوتات `api/webhook/*` وميدل وير `verify.utdgames.webhook` و`UtdGamesClient` وجداولها) وأعمدة `game_provider_settings` الميتة؛ بانر الفوز بقى وظيفة الإضافة `BroadcastGameWin` من غير اعتماد على ميزة تانية.
- **1.0.0 (فصل الدفعة 3):** أول نسخة كإضافة للألعاب (كانت جزء من الأم): نداءات المحفظة والـwebhooks والإعدادات والموديلات والـmiddleware والـobservers والميجريشن (17) جوه `Modules/GamesUtd`. صف مفتاح `games_utd`. شاشة حفظ كارت المزوّد بقت كنترولر الإضافة (`Web/GameProviderSettingController`) بدل `gameSettings` في كنترولر الكتالوج. موديلات `PercentageGame*` رجعت مع علاقة `User::gamePercentage` من الـprovider.
