# requires و conflicts بإصدار: فرض القيود (R23)

الميزة بتكتب في `feature.json`:

- `requires: ["gifts@^1.4"]`: لازم gifts على القرص يكون في القيد.
- `conflicts: ["voice_rooms@<1.5.203"]`: ما تتركّبش لو voice_rooms المتركّبة جوه القيد. `conflicts` من غير قيد = أي إصدار.

الإصدار الفعلي = `version` في `feature.json` على القرص (الكود اللي بيشتغل). المقارنة بـ`composer/semver` في `App\Features\RequiresVersions`.

## فين بيتفرض
| المكان | مخالفة جديدة | مخالفة في القايمة المعروفة (`app/Features/requires-known-violations.json`) |
|---|---|---|
| `feature:install` و`feature:preflight` (plan) | خطأ، قبل أي كتابة | تحذير |
| `feature:upgrade` (حتى dry-run) | خطأ، قبل أي كتابة، للميزة وللمتركّبين اللي قيدهم عليها | تحذير |
| `feature:validate` | `requires_version_unmet` أو `conflicts_version_met` | تحذير |
| الإقلاع | تقرير بس (`FeatureRegistry::warnings()`، `appgo:watch-disk`، كارت الميزة) | تقرير بس |

القايمة المعروفة بتصغر بس: صاحب الميزة يصلّح القيد (`mall@^1 || ^2`) ويمسح سطره في نفس الكوميت. إضافة سطر تحتاج موافقة مراجعة.

## قلب الإقلاع لفرض (بعد ما القايمة تبقى صفر ومسح قراية على كل الأشجار بصفر مخالفة)
1. كوميت لوحده: `config/features.php` → `'enforce_requires_versions' => true`.
2. **فورًا بعد النشر (إجباري للـops):** `php artisan feature:cache`. من غيره كل طلب بيعمل scan كامل لكل `feature.json` لحد ما الكاش يتجمّد (الكاش القديم مابيتصدّقش لما قيمة المفتاح تختلف). التغيير بيبان فورًا (الكاش بيحفظ قيمة المفتاح اللي اتعمل بيها)، والأمر بيجمّد الإجابة الجديدة وبيوقّف الـscan.
3. الميزة اللي قيدها مكسور بتطلع من الإقلاع ومعاها اللي معتمد عليها بس، والجملة في `feature:cache` و`appgo:watch-disk` وصفحة الميزات. التطبيق بيقلع. ماتبقاش `throw`.

## الرجوع في الطوارئ
`'enforce_requires_versions' => false` ← نشر ← `php artisan feature:cache`.

## للسكربت الآمن (`feature:preflight`)
`FeatureInstaller::dependentsRequiresProblems(string $slug): array{errors, warnings}` بتجيب الميزات المتركّبة اللي قيدها (requires أو conflicts) على `$slug` هيتكسر بالإصدار اللي على قرص الـinstaller (شجرة الـstaging). النداء لكل ميزة هتتحدّث: `$installer->dependentsRequiresProblems($slug)`، والـerrors تتحول BLOCKS والـwarnings تتطبع.

## optional بقيد
`optional: ["x@^2"]` ما بيمنعش حاجة: لو x على القرص بإصدار برّه القيد، الميزة بتتحمّل وبتظهر جملة تحذير في `feature:validate` وفي الإقلاع (`warnings()` و`appgo:watch-disk`).
