package com.settlesmart.finance

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {

    companion object {
        private const val PAYWALL_CHANNEL = "com.settlesmart.finance/paywall"
    }

    private var pendingPaywallResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
    }

    private val paywallLauncher = registerForActivityResult(
        ActivityResultContracts.StartActivityForResult(),
    ) { activityResult ->
        val callback = pendingPaywallResult
        pendingPaywallResult = null
        val outcome = if (activityResult.resultCode == Activity.RESULT_OK) {
            activityResult.data?.getStringExtra(SettleSmartPaywallActivity.EXTRA_OUTCOME)
                ?: SettleSmartPaywallActivity.OUTCOME_DISMISSED
        } else {
            SettleSmartPaywallActivity.OUTCOME_DISMISSED
        }
        callback?.success(outcome)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            PAYWALL_CHANNEL,
        ).setMethodCallHandler { call, result ->
            if (call.method != "presentPaywall") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            if (pendingPaywallResult != null) {
                result.error("ALREADY_ACTIVE", "Paywall is already presented", null)
                return@setMethodCallHandler
            }
            pendingPaywallResult = result
            val isMandatory = call.argument<Boolean>("mandatory") ?: false
            try {
                val intent = Intent(this, SettleSmartPaywallActivity::class.java).apply {
                    putExtra(SettleSmartPaywallActivity.EXTRA_MANDATORY, isMandatory)
                }
                paywallLauncher.launch(intent)
            } catch (e: Exception) {
                pendingPaywallResult = null
                result.error("LAUNCH_FAILED", e.message, null)
            }
        }
    }

    override fun onDestroy() {
        pendingPaywallResult = null
        super.onDestroy()
    }
}
