package com.josephabel.native_dialog_plus

import android.text.Editable
import android.text.InputFilter
import android.text.InputType
import android.text.TextWatcher
import android.util.TypedValue
import android.view.View
import android.view.WindowManager
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.TextView
import android.widget.LinearLayout
import android.widget.Button
import com.google.android.material.bottomsheet.BottomSheetDialog
import android.view.LayoutInflater
import android.app.Activity
import android.app.AlertDialog
import android.content.Context
import android.content.DialogInterface
import androidx.annotation.NonNull
import android.graphics.drawable.ColorDrawable
import android.graphics.Color
import android.graphics.drawable.InsetDrawable
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result


class NativeDialogPlusPlugin: FlutterPlugin, MethodCallHandler, ActivityAware {
    private lateinit var channel : MethodChannel
    private var activity: Activity? = null

    override fun onAttachedToEngine(@NonNull flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(flutterPluginBinding.binaryMessenger, "native_dialog_plus")
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(@NonNull call: MethodCall, @NonNull result: Result) {
  
        when (call.method) {
            "showDialog" -> {
                
                val title = call.argument<String?>("title") ?: ""
                val message = call.argument<String>("message") ?: ""
                val buttons = call.argument<List<Map<String, Any>>>("actions")
                val styleShow = call.argument<Int>("style")

                if (buttons != null) {
                    val cancelable = call.argument<Boolean>("cancelable") ?: true
                    val textField = call.argument<Map<String, Any?>>("textField")
                    val buttonConfigs = buttons.mapIndexed { index, button ->
                        val text = button["text"] as String
                        val style = button["style"] as Int
                        val requiresText = button["requiresText"] as? Boolean ?: false
                        NativeDialogPlusAction(text, style, requiresText) {
                            result.success(index)
                        }
                    }


                    //Show ActionSheet or AlertDialog based on style
                    if (styleShow == 0) {
                        // ActionSheet style for Android
                        showActionSheet(title, buttonConfigs, cancelable, result)
                    } else {
                        // Default Alert style
                        showDialog(title, message, buttonConfigs, cancelable, textField, result)
                    }
                    
                } else {
                    result.error("INVALID_ARGUMENT", "Buttons argument is missing or invalid", null)
                }
                
                
               
            }
            else -> {
                result.notImplemented()
            }
        }
    }

    override fun onDetachedFromEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onDetachedFromActivity() {
        activity = null
    }

    private fun showActionSheet(
    title: String,
    actions: List<NativeDialogPlusAction>,
    cancelable: Boolean,
    result: Result
) {
    val bottomSheetDialog = BottomSheetDialog(activity ?: throw NullPointerException(), R.style.NativeDialogStyle)

    // Inflate custom layout for BottomSheetDialog
    val view = LayoutInflater.from(activity).inflate(R.layout.action_sheet_layout, null)

    // Set white background for the dialog
    view.setBackgroundColor(Color.WHITE)

    // Set title if available
    val titleView: TextView = view.findViewById(R.id.title)
    if (title.isNotEmpty()) {
        titleView.text = title
        titleView.visibility = View.VISIBLE
        titleView.setPadding(8, 8, 8, 8)
        titleView.setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
        titleView.setTextColor(Color.GRAY)
    }

    // Set actions (buttons) dynamically based on the list provided
    val actionContainer: LinearLayout = view.findViewById(R.id.action_container)
    actions.forEachIndexed { index, action ->
        val button = Button(activity).apply {
            text = action.text
            textAlignment = View.TEXT_ALIGNMENT_VIEW_START
            gravity = android.view.Gravity.START or android.view.Gravity.CENTER_VERTICAL
            setOnClickListener {
                result.success(index)
                bottomSheetDialog.dismiss()
            }

            setBackgroundResource(R.drawable.rounded_button)

            val layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            )

            // Style 2 = destructive → red text
            if (action.style == 2) {
                setTextColor(Color.RED)
            } else {
                setTextColor(Color.BLACK)
            }
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            paint.isFakeBoldText = true

            this.layoutParams = layoutParams
        }
        actionContainer.addView(button)
    }

    bottomSheetDialog.setCancelable(cancelable)
    bottomSheetDialog.setCanceledOnTouchOutside(cancelable)
    if (cancelable) {
        bottomSheetDialog.setOnCancelListener { result.success(-1) }
    }

    // Set transparent background for BottomSheetDialog
    bottomSheetDialog.window?.setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT))

    // Set content view and show the dialog
    bottomSheetDialog.setContentView(view)
    bottomSheetDialog.show()
}


    private fun showDialog(
        title: String,
        message: String,
        buttons: List<NativeDialogPlusAction>,
        cancelable: Boolean,
        textField: Map<String, Any?>?,
        result: Result
    ) {
        val context = activity ?: throw NullPointerException()
        val builder = AlertDialog.Builder(context, R.style.NativeDialogStyle)
            .setTitle(title)
            .setMessage(message)
            .setCancelable(cancelable)

        val editText = textField?.let { createEditText(context, it) }
        if (editText != null) {
            val padding = TypedValue.applyDimension(
                TypedValue.COMPLEX_UNIT_DIP, 20f, context.resources.displayMetrics
            ).toInt()
            val container = FrameLayout(context).apply {
                setPadding(padding, padding / 2, padding, 0)
                addView(editText)
            }
            builder.setView(container)
        }

        // Add buttons to the dialog
        buttons.forEachIndexed { index, action ->
            val listener = DialogInterface.OnClickListener { _, _ ->
                if (editText != null) {
                    result.success(mapOf("index" to index, "text" to editText.text.toString()))
                } else {
                    result.success(index)
                }
            }
            when (action.style) {
                0 -> builder.setPositiveButton(action.text, listener)
                1 -> builder.setNeutralButton(action.text, listener)
                2 -> builder.setNegativeButton(action.text, listener)
            }
        }

        if (cancelable) {
            builder.setOnCancelListener { result.success(-1) }
        }

        val alertDialog = builder.create()

        val back = ColorDrawable(Color.WHITE)
        val inset = InsetDrawable(back, 20, 20, 20, 20)
        alertDialog.window?.setBackgroundDrawable(inset)

        if (editText != null) {
            alertDialog.window?.setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_STATE_VISIBLE)
        }

        alertDialog.show()

        alertDialog.getButton(AlertDialog.BUTTON_NEGATIVE)?.setTextColor(Color.RED)
        alertDialog.getButton(AlertDialog.BUTTON_POSITIVE)?.setTextColor(Color.parseColor("#2196F3"))

        if (editText != null && textField != null) {
            val minLength = (textField["minLength"] as? Int) ?: 1
            val textButtons = buttons.mapNotNull { action ->
                if (!action.requiresText) return@mapNotNull null
                when (action.style) {
                    0 -> alertDialog.getButton(AlertDialog.BUTTON_POSITIVE)
                    1 -> alertDialog.getButton(AlertDialog.BUTTON_NEUTRAL)
                    2 -> alertDialog.getButton(AlertDialog.BUTTON_NEGATIVE)
                    else -> null
                }
            }
            val updateButtons = {
                val enabled = editText.text.toString().trim().length >= minLength
                textButtons.forEach { it.isEnabled = enabled }
            }
            editText.addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {}
                override fun afterTextChanged(s: Editable?) = updateButtons()
            })
            updateButtons()
            editText.requestFocus()
        }
    }

    private fun createEditText(context: Context, textField: Map<String, Any?>): EditText {
        return EditText(context).apply {
            (textField["maxLength"] as? Int)?.let {
                filters = arrayOf(InputFilter.LengthFilter(it))
            }
            setText(textField["text"] as? String ?: "")
            hint = textField["placeholder"] as? String
            isSingleLine = true
            inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_CAP_WORDS
            setSelectAllOnFocus(true)
            selectAll()
        }
    }

    data class NativeDialogPlusAction(
        val text: String,
        val style: Int,
        val requiresText: Boolean,
        val onPressed: () -> Unit
    )

}