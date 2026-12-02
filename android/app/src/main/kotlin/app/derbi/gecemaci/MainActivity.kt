package app.derbi.gecemaci

import android.annotation.SuppressLint
import android.os.Bundle
import android.view.KeyEvent
import android.view.View
import android.view.WindowManager
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.activity.ComponentActivity
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import androidx.webkit.WebViewAssetLoader

class MainActivity : ComponentActivity() {
  private lateinit var web: WebView

  @SuppressLint("SetJavaScriptEnabled")
  override fun onCreate(savedInstanceState: Bundle?) {
    super.onCreate(savedInstanceState)
    window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

    val loader = WebViewAssetLoader.Builder()
      .addPathHandler("/", WebViewAssetLoader.AssetsPathHandler(this))
      .build()

    web = WebView(this)
    web.setBackgroundColor(0xFF07110C.toInt())
    web.isFocusable = true
    web.isFocusableInTouchMode = true
    web.overScrollMode = View.OVER_SCROLL_NEVER
    web.settings.apply {
      javaScriptEnabled = true
      domStorageEnabled = true
      mediaPlaybackRequiresUserGesture = false
      allowFileAccess = false
      allowContentAccess = false
      useWideViewPort = true
      loadWithOverviewMode = true
    }
    web.webViewClient = object : WebViewClient() {
      override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest) =
        loader.shouldInterceptRequest(request.url)
    }

    setContentView(web)
    WindowCompat.setDecorFitsSystemWindows(window, false)
    WindowInsetsControllerCompat(window, web).apply {
      hide(WindowInsetsCompat.Type.systemBars())
      systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
    }
    web.loadUrl("https://appassets.androidplatform.net/index.html")
    web.requestFocus()
  }

  override fun onResume() {
    super.onResume()
    if (::web.isInitialized) web.requestFocus()
  }

  // Android TV remotes and Bluetooth HID controllers do not expose the same
  // browser Gamepad API surface on every WebView version. Forward standard
  // Android key events into the game's shared keyboard bindings as a fallback.
  private fun pageCode(keyCode: Int): String? = when (keyCode) {
    KeyEvent.KEYCODE_DPAD_LEFT, KeyEvent.KEYCODE_SYSTEM_NAVIGATION_LEFT -> "ArrowLeft"
    KeyEvent.KEYCODE_DPAD_RIGHT, KeyEvent.KEYCODE_SYSTEM_NAVIGATION_RIGHT -> "ArrowRight"
    KeyEvent.KEYCODE_DPAD_UP, KeyEvent.KEYCODE_SYSTEM_NAVIGATION_UP -> "ArrowUp"
    KeyEvent.KEYCODE_DPAD_DOWN, KeyEvent.KEYCODE_SYSTEM_NAVIGATION_DOWN -> "ArrowDown"
    KeyEvent.KEYCODE_BUTTON_A -> "KeyJ"
    KeyEvent.KEYCODE_BUTTON_B -> "Escape"
    KeyEvent.KEYCODE_BUTTON_X -> "KeyK"
    KeyEvent.KEYCODE_BUTTON_Y -> "KeyL"
    KeyEvent.KEYCODE_BUTTON_L1 -> "KeyQ"
    KeyEvent.KEYCODE_BUTTON_R1 -> "KeyE"
    KeyEvent.KEYCODE_BUTTON_L2 -> "ShiftLeft"
    KeyEvent.KEYCODE_BUTTON_R2 -> "Space"
    KeyEvent.KEYCODE_BUTTON_START -> "Enter"
    KeyEvent.KEYCODE_BUTTON_SELECT -> "Tab"
    KeyEvent.KEYCODE_BUTTON_THUMBL -> "KeyQ"
    KeyEvent.KEYCODE_BUTTON_THUMBR -> "KeyE"
    KeyEvent.KEYCODE_BACK -> "BrowserBack"
    else -> null
  }

  override fun onKeyDown(keyCode: Int, event: KeyEvent): Boolean {
    val code = pageCode(keyCode)
    if (code != null) {
      if (event.repeatCount == 0) dispatchPageKey(code, true)
      return true
    }
    return super.onKeyDown(keyCode, event)
  }

  override fun onKeyUp(keyCode: Int, event: KeyEvent): Boolean {
    val code = pageCode(keyCode)
    if (code != null) {
      dispatchPageKey(code, false)
      return true
    }
    return super.onKeyUp(keyCode, event)
  }

  private fun dispatchPageKey(code: String, down: Boolean) {
    val action = if (down) "keydown" else "keyup"
    val script = "window.dispatchEvent(new KeyboardEvent('$action',{code:'$code',key:'$code',bubbles:true}));"
    if (::web.isInitialized) web.evaluateJavascript(script, null)
  }
}
