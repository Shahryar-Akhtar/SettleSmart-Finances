package com.settlesmart.finance

import android.app.Activity
import android.app.Dialog
import android.content.Intent
import android.content.res.ColorStateList
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import android.graphics.drawable.ColorDrawable
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.RippleDrawable
import android.os.Bundle
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.Window
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import androidx.activity.OnBackPressedCallback
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import androidx.fragment.app.FragmentActivity
import com.revenuecat.purchases.CustomerInfo
import com.revenuecat.purchases.PurchasesError
import com.revenuecat.purchases.models.StoreTransaction
import com.revenuecat.purchases.ui.revenuecatui.PaywallListener
import com.revenuecat.purchases.ui.revenuecatui.views.PaywallView

/**
 * Full-screen host activity for RevenueCat's native [PaywallView].
 *
 * Hosting the Compose paywall in its own [FragmentActivity] prevents Flutter
 * SurfaceProducer / HardwareRenderer contention during Test Store billing dialogs,
 * enforces Obsidian safe-area insets below the status bar, and surfaces explicit
 * feedback dialogs for empty restores or billing errors.
 */
class SettleSmartPaywallActivity : FragmentActivity() {

    companion object {
        const val EXTRA_MANDATORY = "mandatory"
        const val EXTRA_OUTCOME = "outcome"
        const val OUTCOME_PURCHASED = "purchased"
        const val OUTCOME_RESTORED = "restored"
        const val OUTCOME_DISMISSED = "dismissed"
        const val OUTCOME_SIGN_OUT = "sign_out"

        private val COLOR_OBSIDIAN_BG = Color.parseColor("#0A0F12")
        private val COLOR_DIALOG_SURFACE = Color.parseColor("#11171E")
        private val COLOR_EMERALD = Color.parseColor("#10B981")
        private val COLOR_GOLD = Color.parseColor("#D4AF37")
        private val COLOR_MUTED_SLATE = Color.parseColor("#94A3B8")
        private val COLOR_BORDER = Color.argb(31, 255, 255, 255)
        private val SUPPORTED_ENTITLEMENTS = listOf("settlesmart_premium", "premium")
    }

    private var didFinishWithResult = false
    private var isShowingFeedbackDialog = false
    private var isMandatory = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        isMandatory = intent?.getBooleanExtra(EXTRA_MANDATORY, false) ?: false

        WindowCompat.setDecorFitsSystemWindows(window, false)
        window.setBackgroundDrawable(ColorDrawable(COLOR_OBSIDIAN_BG))
        WindowInsetsControllerCompat(window, window.decorView).apply {
            isAppearanceLightStatusBars = false
            isAppearanceLightNavigationBars = false
        }

        val rootContainer = FrameLayout(this).apply {
            setBackgroundColor(COLOR_OBSIDIAN_BG)
            layoutParams = ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT,
            )
        }

        ViewCompat.setOnApplyWindowInsetsListener(rootContainer) { view, insets ->
            val systemBars = insets.getInsets(
                WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout(),
            )
            view.setPadding(
                systemBars.left,
                systemBars.top,
                systemBars.right,
                systemBars.bottom,
            )
            WindowInsetsCompat.CONSUMED
        }

        val paywallView = PaywallView(this).apply {
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
            )
            setDismissHandler {
                if (isMandatory) {
                    showMandatoryPlanRequiredDialog()
                } else {
                    finishWithOutcome(OUTCOME_DISMISSED)
                }
            }
            setPaywallListener(createPaywallListener())
        }

        rootContainer.addView(paywallView)
        setContentView(rootContainer)

        onBackPressedDispatcher.addCallback(
            this,
            object : OnBackPressedCallback(true) {
                override fun handleOnBackPressed() {
                    if (isMandatory) {
                        showMandatoryPlanRequiredDialog()
                    } else {
                        finishWithOutcome(OUTCOME_DISMISSED)
                    }
                }
            },
        )
    }

    private fun createPaywallListener(): PaywallListener = object : PaywallListener {
        override fun onPurchaseCompleted(
            customerInfo: CustomerInfo,
            storeTransaction: StoreTransaction,
        ) {
            if (hasActiveEntitlement(customerInfo)) {
                finishWithOutcome(OUTCOME_PURCHASED)
                return
            }
            showStatusDialog(
                title = "Purchase Processing",
                message = "Your purchase was received and is syncing with the store. Try tapping Restore Purchases in a moment if Pro does not unlock immediately.",
                accentColor = COLOR_GOLD,
            )
        }

        override fun onPurchaseCancelled() {
            // Keep the paywall open when the user dismisses the store sheet.
        }

        override fun onPurchaseError(error: PurchasesError) {
            // RevenueCat's native PaywallView already presents its Compose AlertDialog for errors.
        }

        override fun onRestoreCompleted(customerInfo: CustomerInfo) {
            if (hasActiveEntitlement(customerInfo)) {
                finishWithOutcome(OUTCOME_RESTORED)
                return
            }
            showStatusDialog(
                title = "No Active Purchases Found",
                message = "We checked your store account, but no active SettleSmart Pro subscription was found to restore.\n\nMake sure you are signed into the account you originally subscribed with, or start your 7-day free trial.",
                accentColor = COLOR_GOLD,
            )
        }

        override fun onRestoreError(error: PurchasesError) {
            // RevenueCat's native PaywallView already presents its Compose AlertDialog for errors.
        }
    }

    private fun hasActiveEntitlement(customerInfo: CustomerInfo): Boolean {
        return SUPPORTED_ENTITLEMENTS.any { id ->
            customerInfo.entitlements[id]?.isActive == true
        }
    }

    private fun finishWithOutcome(outcome: String) {
        if (didFinishWithResult || isFinishing) return
        didFinishWithResult = true
        setResult(
            Activity.RESULT_OK,
            Intent().putExtra(EXTRA_OUTCOME, outcome),
        )
        finish()
    }

    private fun showMandatoryPlanRequiredDialog() {
        showStatusDialog(
            title = "Select a Plan to Continue",
            message = "Your account is signed up! Please choose the Monthly or Yearly plan to start your 7-day free trial and continue into SettleSmart.",
            accentColor = COLOR_EMERALD,
            primaryButtonText = "Choose a Plan",
            secondaryActionLabel = "Sign Out",
            onSecondaryAction = { finishWithOutcome(OUTCOME_SIGN_OUT) },
        )
    }

    private fun showStatusDialog(
        title: String,
        message: String,
        accentColor: Int,
        primaryButtonText: String = "Got It",
        secondaryActionLabel: String? = null,
        onSecondaryAction: (() -> Unit)? = null,
    ) {
        if (isFinishing || isDestroyed || didFinishWithResult || isShowingFeedbackDialog) {
            return
        }
        isShowingFeedbackDialog = true

        val dialog = Dialog(this).apply {
            requestWindowFeature(Window.FEATURE_NO_TITLE)
            window?.setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT))
        }

        val cardBackground = GradientDrawable().apply {
            setColor(COLOR_DIALOG_SURFACE)
            cornerRadius = dpF(24f)
            setStroke(dp(1f), COLOR_BORDER)
        }

        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            background = cardBackground
            setPadding(dp(24f), dp(24f), dp(24f), dp(20f))
        }

        val badgeSize = dp(52f)
        val badgeView = _StatusBadgeView(this, accentColor).apply {
            layoutParams = LinearLayout.LayoutParams(badgeSize, badgeSize)
        }
        card.addView(badgeView)

        val titleView = TextView(this).apply {
            text = title
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 18f)
            setTypeface(typeface, Typeface.BOLD)
            gravity = Gravity.CENTER
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply {
                topMargin = dp(16f)
            }
        }
        card.addView(titleView)

        val messageView = TextView(this).apply {
            text = message
            setTextColor(COLOR_MUTED_SLATE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13.5f)
            gravity = Gravity.CENTER
            setLineSpacing(0f, 1.32f)
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply {
                topMargin = dp(10f)
            }
        }
        card.addView(messageView)

        val buttonShape = GradientDrawable().apply {
            setColor(COLOR_EMERALD)
            cornerRadius = dpF(14f)
        }
        val buttonBg = RippleDrawable(
            ColorStateList.valueOf(Color.argb(56, 255, 255, 255)),
            buttonShape,
            null,
        )

        val button = TextView(this).apply {
            text = primaryButtonText
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            setTypeface(typeface, Typeface.BOLD)
            gravity = Gravity.CENTER
            background = buttonBg
            isClickable = true
            isFocusable = true
            setPadding(0, dp(14f), 0, dp(14f))
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply {
                topMargin = dp(22f)
            }
            setOnClickListener { dialog.dismiss() }
        }
        card.addView(button)

        if (secondaryActionLabel != null && onSecondaryAction != null) {
            val secondaryButton = TextView(this).apply {
                text = secondaryActionLabel
                setTextColor(COLOR_MUTED_SLATE)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 13.5f)
                setTypeface(typeface, Typeface.BOLD)
                gravity = Gravity.CENTER
                isClickable = true
                isFocusable = true
                setPadding(dp(12f), dp(12f), dp(12f), dp(4f))
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                ).apply {
                    topMargin = dp(8f)
                }
                setOnClickListener {
                    dialog.dismiss()
                    onSecondaryAction()
                }
            }
            card.addView(secondaryButton)
        }

        val maxCardWidth = (resources.displayMetrics.widthPixels - dp(48f))
            .coerceAtMost(dp(360f))
        dialog.setContentView(
            card,
            ViewGroup.LayoutParams(maxCardWidth, ViewGroup.LayoutParams.WRAP_CONTENT),
        )
        dialog.setOnDismissListener {
            isShowingFeedbackDialog = false
        }
        dialog.show()
    }

    private fun dp(value: Float): Int = dpF(value).toInt()

    private fun dpF(value: Float): Float {
        return TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            value,
            resources.displayMetrics,
        )
    }

    private class _StatusBadgeView(
        context: android.content.Context,
        accentColor: Int,
    ) : View(context) {
        private val density = resources.displayMetrics.density
        private val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(36, Color.red(accentColor), Color.green(accentColor), Color.blue(accentColor))
            style = Paint.Style.FILL
        }
        private val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(90, Color.red(accentColor), Color.green(accentColor), Color.blue(accentColor))
            style = Paint.Style.STROKE
            strokeWidth = 1.2f * density
        }
        private val iconPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = accentColor
            style = Paint.Style.STROKE
            strokeWidth = 2.1f * density
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }

        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            val cx = width / 2f
            val cy = height / 2f
            val radius = (minOf(width, height) / 2f) - strokePaint.strokeWidth
            canvas.drawCircle(cx, cy, radius, fillPaint)
            canvas.drawCircle(cx, cy, radius, strokePaint)

            val halfW = radius * 0.34f
            val halfH = radius * 0.40f
            val rect = RectF(cx - halfW, cy - halfH, cx + halfW, cy + halfH)
            canvas.drawRoundRect(rect, 3f * density, 3f * density, iconPaint)
            canvas.drawLine(cx - halfW * 0.45f, cy - halfH * 0.25f, cx + halfW * 0.45f, cy - halfH * 0.25f, iconPaint)
            canvas.drawLine(cx - halfW * 0.45f, cy + halfH * 0.15f, cx + halfW * 0.20f, cy + halfH * 0.15f, iconPaint)
        }
    }
}
