package sa.smartble.smartble_parent

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager

/**
 * تبديل أيقونة المُشغِّل على أندرويد — المنطق وحده، بلا قناةٍ ولا مستقبِل.
 *
 * لا توجد واجهة لتغيير أيقونة تطبيق مثبَّت، فالمتاح أن يُعلن في البيان عدّة
 * `<activity-alias>` لكلٍّ أيقونته، ثم يُفعَّل واحد ويُطفأ الباقي. وما يميّز
 * هذا عن استدعاء عابر أنّ الحالة تُحفظ في `PackageManager` -- أي في نظام
 * الجهاز لا في التطبيق -- فتبقى بعد حذف بيانات التطبيق وبعد تحديثه، ولا
 * تزول إلا بإزالة التطبيق. ومن هنا جاءت القواعد المعلّقة في البيان.
 *
 * وفُصل عن `AppIconChannel` لأنّ له مستعمِلَين لا واحدًا: القناة تبدّل بأمرٍ
 * من دارت والتطبيق مفتوح، و`IconNudgeReceiver` يبدّل بأمرٍ من الخادم
 * والتطبيق مغلق -- حيث لا محرّك دارت أصلًا.
 */
object AppIconSwitcher {

    const val DEFAULT_KEY = "default"
    private const val MAIN = ".MainActivity"

    /**
     * حزمة الأصناف (namespace)، لا معرّف التطبيق (applicationId).
     *
     * هما اليوم سواء في هذا المشروع، لكنهما يفترقان بمجرّد إضافة
     * `applicationIdSuffix` لنسخة التصحيح أو أي flavor -- وعندها يصير
     * `packageName` مثلًا sa.smartble.smartble_parent.debug بينما تبقى أصناف
     * الـ alias في sa.smartble.smartble_parent، فلا يُعثر على أيٍّ منها
     * ويفشل التبديل بخطأ لا يدلّ على سببه. فتُشتَقّ الحزمة من صنفٍ حقيقي.
     */
    private val classPackage: String =
        MainActivity::class.java.name.substringBeforeLast('.')

    /**
     * مفتاح الأيقونة في دارت وفي الخادم -> اسم الـ alias في البيان.
     * ثابتٌ إلى الأبد.
     *
     * الخمسة الأولى مناسبات يحسبها التطبيق من جدول اللوحة، والأخيرتان
     * تنبيهان يأمر بهما الخادم (`AppIconNudgePolicy`). وهما في الخريطة نفسها
     * عن قصد: `apply` تُطفئ كلَّ ما عدا المطلوب، فلو نقص مفتاحُ تنبيهٍ منها
     * لبقي مُفعَّلًا بعد زوال سببه -- أي لبقيت أيقونة التنبيه إلى الأبد.
     */
    val ALIASES = linkedMapOf(
        "hijri_new_year" to ".IconHijriNewYear",
        "ramadan" to ".IconRamadan",
        "eid" to ".IconEid",
        "school_start" to ".IconSchoolStart",
        "national_day" to ".IconNationalDay",
        "behavior_alert" to ".IconBehaviorAlert",
        "inactivity" to ".IconInactivity",
    )

    /** المفتاح الفعّال الآن، أو `default` إن كان المُشغِّل هو الأصلي. */
    fun currentKey(context: Context): String {
        val pm = context.packageManager
        for ((key, alias) in ALIASES) {
            if (state(pm, context, alias) == PackageManager.COMPONENT_ENABLED_STATE_ENABLED) {
                return key
            }
        }
        return DEFAULT_KEY
    }

    /** يُرجع true إن تغيّرت الأيقونة فعلًا. */
    fun apply(context: Context, key: String): Boolean {
        if (key != DEFAULT_KEY && !ALIASES.containsKey(key)) {
            throw IllegalArgumentException("مفتاح أيقونة غير معروف: $key")
        }
        if (currentKey(context) == key) return false

        val pm = context.packageManager
        val wanted = if (key == DEFAULT_KEY) MAIN else ALIASES.getValue(key)

        // التفعيل أولًا ثم الإطفاء، ولو بدا الترتيب تفصيلًا: لو انعكس وقُتلت
        // العملية بين الخطوتين (وهو وارد؛ تبديل مكوّنات المُشغِّل يوقظ
        // اللانشر ويُعيد بناءه) لبقي التطبيق بلا أي مكوّن مُشغَّل -- أي بلا
        // أيقونة ولا طريقة لفتحه.
        setState(pm, context, wanted, enabled = true)
        for (component in ALIASES.values + MAIN) {
            if (component != wanted) setState(pm, context, component, enabled = false)
        }
        return true
    }

    private fun setState(
        pm: PackageManager, context: Context, component: String, enabled: Boolean,
    ) {
        pm.setComponentEnabledSetting(
            ComponentName(context, classPackage + component),
            if (enabled) PackageManager.COMPONENT_ENABLED_STATE_ENABLED
            else PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
            // بدونه يقتل النظام العملية فور التبديل، فيُغلق التطبيق في وجه
            // المستخدم لحظةَ ضغطه المفتاح في الإعدادات.
            PackageManager.DONT_KILL_APP,
        )
    }

    private fun state(pm: PackageManager, context: Context, component: String): Int =
        pm.getComponentEnabledSetting(
            ComponentName(context, classPackage + component)
        )
}
