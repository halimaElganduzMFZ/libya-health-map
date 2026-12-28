package ly.libyahealth.libya_health

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Bundle
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

class LocationBridge(private val activity: Activity, messenger: BinaryMessenger) : LocationListener {
    private val channel = MethodChannel(messenger,"ly.libyahealth/location")
    private val manager = activity.getSystemService(Context.LOCATION_SERVICE) as LocationManager
    private var pending: MethodChannel.Result? = null
    private var active = false
    init {
        channel.setMethodCallHandler { call,result ->
            when(call.method) {
                "start" -> {
                    if (permitted()) start(result)
                    else if (pending != null) result.error("busy","Permission request pending",null)
                    else { pending=result; activity.requestPermissions(arrayOf(Manifest.permission.ACCESS_FINE_LOCATION,Manifest.permission.ACCESS_COARSE_LOCATION),7202) }
                }
                "stop" -> { stop(); result.success(null) }
                "settings" -> { activity.startActivity(Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS));result.success(null) }
                else -> result.notImplemented()
            }
        }
    }
    private fun permitted() = activity.checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION)==PackageManager.PERMISSION_GRANTED || activity.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION)==PackageManager.PERMISSION_GRANTED
    fun permissionResult(code:Int):Boolean {
        if(code!=7202)return false
        val result=pending;pending=null
        if(result!=null) { if(permitted()) start(result) else result.error("location_denied","Location permission denied",null) }
        return true
    }
    @Suppress("MissingPermission")
    private fun start(result:MethodChannel.Result) {
        try {
            stop()
            val providers=mutableListOf<String>()
            if(activity.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION)==PackageManager.PERMISSION_GRANTED && manager.isProviderEnabled(LocationManager.GPS_PROVIDER))providers.add(LocationManager.GPS_PROVIDER)
            if(manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER))providers.add(LocationManager.NETWORK_PROVIDER)
            if(providers.isEmpty()){result.error("location_disabled","Location services disabled",null);return}
            active=true
            providers.forEach { manager.requestLocationUpdates(it,2500L,4f,this) }
            result.success(null)
            providers.mapNotNull { manager.getLastKnownLocation(it) }.filter { System.currentTimeMillis()-it.time<60000 }
                .minByOrNull { it.accuracy }?.let { onLocationChanged(it) }
        } catch(error:Exception) { active=false;result.error("location_unavailable","Unable to read location",null) }
    }
    fun stop() { active=false;manager.removeUpdates(this) }
    override fun onLocationChanged(location:Location) {
        if(!active)return
        channel.invokeMethod("location",mapOf("latitude" to location.latitude,"longitude" to location.longitude,"accuracy" to if(location.hasAccuracy())location.accuracy.toDouble() else null,"timestamp" to location.time))
    }
    override fun onProviderEnabled(provider:String) {}
    override fun onProviderDisabled(provider:String) { if(active)channel.invokeMethod("providerDisabled",null) }
    @Deprecated("Deprecated by Android")
    override fun onStatusChanged(provider:String?,status:Int,extras:Bundle?) {}
}
