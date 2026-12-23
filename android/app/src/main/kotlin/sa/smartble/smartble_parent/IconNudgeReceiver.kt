package sa.smartble.smartble_parent

import android.app.ActivityManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

/**
 * يبدّل أيقونة التطبيق بأمرٍ من الخادم والتطبيق مغلق.
 *
 * ### لماذا مستقبِلٌ أصليّ لا معالِجٌ في دارت
 *
 * `FirebaseMessaging.onBackgroundMessage` يشتغل في عزلةِ دارت منفصلة يُسجَّل
 * فيها `GeneratedPluginRegistrant` وحده، و`AppIconChannel` يُسجَّل يدويًّا على
 * محرّك `MainActivity` -- فهو غير موجودٍ هناك أصلًا، و`invokeMethod` منه
 * يرمي `MissingPluginException`. فالتبديل يقع هنا، في كوتلن، بلا محرّك دارت.
 *
 * ### لماذا لا يصطدم بمستقبِل الإضافة
 *
 * `com.google.android.c2dm.intent.RECEIVE` بثٌّ لا خدمة: كلُّ مستقبِلٍ
 * معلَنٍ له في الحزمة يناله. وحزمة `firebase-messaging` نفسها تُعلن
 * `FirebaseInstanceIdReceiver`، وإضافةُ فلاتر تُعلن فوقه
 * `FlutterFirebaseMessagingReceiver`، وكلاهما يعمل اليوم جنبًا إلى جنب --
 * وهذا هو الدليل العمليّ على أنّ ثالثًا يعمل مثلهما. ولا يُلغي أيٌّ منهما
 * البثَّ (`abortBroadcast`)، فلا ينقطع عمّن بعده.
 *
 * والإذن `com.google.android.c2dm.permission.SEND` في البيان ليس تجميلًا:
 * بدونه يستطيع أيُّ تطبيقٍ على الجهاز أن يبثّ هذا الفعل فيبدّل أيقونتنا.
 *
 * ### الأمر لا يُطاع إن أطفأ المستخدم الميزة
 *
 * المفتاح محلّيٌّ على الجهاز ولا يُحفظ في حساب وليّ الأمر، فلا سبيل للخادم
 * إلى قراءته -- فالفحص هنا لا هناك: الأمر يصل ويُهمَل.
 *
 * ### ولا يُطاع والتطبيق مفتوح
 *
 * الأيقونةُ تنبيهٌ لمن ليس في التطبيق. فمن يقرأ ملاحظةَ ابنه الآن لا يحتاج
 * أن يُنبَّه إليها، والتبديلُ وهو ينظر إلى الشاشة لا يُرى أصلًا -- ثم يبقى
 * مُلبَسًا حتى الإقلاع البارد التالي، فيصير تنبيهًا بلا سبب. ومن أتاه الأمرُ
 * والتطبيق في الخلفية حيًّا تتولّاه دارت: `AppIconService.attach` يعيد
 * التوفيق عند العودة إلى المقدّمة.
 */
class IconNudgeReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val key = intent.extras?.getString(DATA_KEY)
        // البثُّ يأتي عن كل إشعارٍ يصل التطبيق، وأكثرُه لا شأن له بالأيقونة.
        if (key.isNullOrBlank()) return

        val app = context.applicationContext
        try {
            if (inForeground()) {
                Log.d(TAG, "أمر تبديل الأيقونة وصل والتطبيق مفتوح")
                return
            }
            if (!nudgeEnabled(app)) {
                Log.d(TAG, "أمر تبديل الأيقونة وصل والميزة مطفأة على الجهاز")
                return
            }
            if (key != AppIconSwitcher.DEFAULT_KEY &&
                !AppIconSwitcher.ALIASES.containsKey(key)
            ) {
                // خادمٌ أحدثُ من هذه النسخة أرسل مفتاحًا لا أيقونة له فيها.
                // الصمت هو الصواب: بناءُ أيقونةٍ لا توجد يفشل بأيّ حال.
                Log.w(TAG, "مفتاح أيقونة لا تعرفه هذه النسخة: $key")
                return
            }
            AppIconSwitcher.apply(app, key)
        } catch (error: Throwable) {
            // مستقبِلٌ يرمي يُسقط العملية كلّها، ومعها وصولُ الإشعار نفسه إلى
            // مستقبِل الإضافة في بعض النسخ. وأيقونةٌ لم تتبدّل أهون من ذلك.
            Log.e(TAG, "تعذّر تبديل الأيقونة: ${error.message}", error)
        }
    }

    /**
     * هل هذه العمليةُ في المقدّمة الآن؟
     *
     * `getMyMemoryState` ساكنةٌ تقرأ حالَ عمليتنا وحدها: لا إذنَ لها ولا
     * نداءَ `getRunningAppProcesses` الذي حجبته أندرويد عن غير صاحبه.
     * و`IMPORTANCE_FOREGROUND` تعني نشاطًا ظاهرًا على الشاشة؛ وما فوقها
     * رقمًا -- `VISIBLE` فما بعدها -- خلفيةٌ بدرجات.
     */
    private fun inForeground(): Boolean {
        val state = ActivityManager.RunningAppProcessInfo()
        ActivityManager.getMyMemoryState(state)
        return state.importance <= ActivityManager.RunningAppProcessInfo.IMPORTANCE_FOREGROUND
    }

    /**
     * مفتاح الميزة كما كتبته دارت.
     *
     * `shared_preferences` يكتب في ملفٍ اسمه `FlutterSharedPreferences`
     * ويسبق كلَّ مفتاحٍ بـ`flutter.`، فالقراءة من كوتلن تحتاج الاسمين معًا.
     * والافتراضي `true` مطابقٌ لافتراضِ دارت على أندرويد
     * (`AppIconService.defaultEnabled`). ولو اختلف الاثنان لعملت المناسبات
     * -- إذ تقرؤها دارت -- وصمتت التنبيهاتُ وحدها، وهو عطبٌ لا يظهر في أي
     * اختبار ولا يشكو منه أحد: لا شيء يُعرض كي يُلاحَظ غيابه.
     */
    private fun nudgeEnabled(context: Context): Boolean =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getBoolean(PREF_ENABLED, true)

    private companion object {
        const val TAG = "IconNudge"

        /** ثابتٌ مشتركٌ مع الخادم (`icon_nudge.NUDGE_DATA_KEY`). */
        const val DATA_KEY = "icon_nudge"

        const val PREFS = "FlutterSharedPreferences"
        const val PREF_ENABLED = "flutter.occasion_icon_enabled"
    }
}
