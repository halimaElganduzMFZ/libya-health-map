package ly.libyahealth.libya_health

import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.view.View
import android.webkit.*
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import org.json.JSONObject

class JourneyMapFactory(private val messenger:BinaryMessenger):PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context:Context,viewId:Int,args:Any?):PlatformView=JourneyMapView(context,viewId,messenger)
}
class JourneyMapView(private val context:Context,id:Int,messenger:BinaryMessenger):PlatformView {
    private val web=WebView(context)
    private val channel=MethodChannel(messenger,"ly.libyahealth/route_map_$id")
    private val handler=Handler(Looper.getMainLooper())
    private var disposed=false
    init {
        web.setBackgroundColor(Color.rgb(237,242,245))
        web.settings.javaScriptEnabled=true
        web.settings.allowFileAccess=false
        web.settings.allowContentAccess=false
        web.settings.mixedContentMode=WebSettings.MIXED_CONTENT_NEVER_ALLOW
        web.settings.cacheMode=WebSettings.LOAD_DEFAULT
        web.settings.userAgentString=web.settings.userAgentString+" LibyaHealth/1.2 (+https://libyanhealthmap.ly)"
        web.settings.setGeolocationEnabled(false)
        web.addJavascriptInterface(object {
            @JavascriptInterface fun postMessage(message:String) {handler.post{if(!disposed)channel.invokeMethod("event",message)}}
        },"RouteMapBridge")
        web.webViewClient=object:WebViewClient(){
            override fun shouldOverrideUrlLoading(view:WebView,request:WebResourceRequest):Boolean {
                val url=request.url
                if(url.scheme=="https" && url.host=="www.openstreetmap.org"){
                    try{context.startActivity(Intent(Intent.ACTION_VIEW,url).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))}catch(error:Exception){}
                }
                return true
            }
            override fun onReceivedError(view:WebView,request:WebResourceRequest,error:WebResourceError){
                if(!disposed)channel.invokeMethod("tileError",null)
            }
        }
        channel.setMethodCallHandler{call,result->
            if(disposed){result.success(null);return@setMethodCallHandler}
            when(call.method){
                "render"->{val json=JSONObject(call.arguments as Map<*,*>).toString();web.evaluateJavascript("window.renderJourney&&window.renderJourney($json)",null);result.success(null)}
                "fit"->{web.evaluateJavascript("window.fitJourney&&window.fitJourney()",null);result.success(null)}
                else->result.notImplemented()
            }
        }
        fun asset(name:String)=context.assets.open("flutter_assets/assets/map/$name").bufferedReader().use{it.readText()}
        val html=asset("journey.html").replace("/*__LEAFLET_CSS__*/",asset("leaflet.css")).replace("/*__LEAFLET_JS__*/",asset("leaflet.js"))
        web.loadDataWithBaseURL("https://libyanhealthmap.ly/map-local/",html,"text/html","UTF-8",null)
    }
    override fun getView():View=web
    override fun dispose(){disposed=true;channel.setMethodCallHandler(null);web.removeJavascriptInterface("RouteMapBridge");web.stopLoading();web.destroy()}
}
