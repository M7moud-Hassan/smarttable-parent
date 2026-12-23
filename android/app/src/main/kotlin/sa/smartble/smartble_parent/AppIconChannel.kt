package sa.smartble.smartble_parent

import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * قناة دارت لتبديل أيقونة المُشغِّل. المنطق في [AppIconSwitcher].
 */
object AppIconChannel {

    private const val CHANNEL = "smartble_parent/app_icon"

    fun register(context: Context, messenger: BinaryMessenger) {
        val app = context.applicationContext
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "isSupported" -> result.success(true)
                "getIcon" -> result.success(AppIconSwitcher.currentKey(app))
                "setIcon" -> try {
                    val key = call.argument<String>("key")
                        ?: AppIconSwitcher.DEFAULT_KEY
                    result.success(AppIconSwitcher.apply(app, key))
                } catch (error: Throwable) {
                    // الفشل هنا تجميلي لا أكثر؛ لا يُرمى إلى دارت كي لا
                    // يُسقط فتحَ التطبيق من أجل أيقونة.
                    result.error("icon_failed", error.message, null)
                }
                else -> result.notImplemented()
            }
        }
    }
}
