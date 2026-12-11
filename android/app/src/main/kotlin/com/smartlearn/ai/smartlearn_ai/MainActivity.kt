package com.smartlearn.ai.smartlearn_ai

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.net.Uri
import android.os.Build
import android.os.ParcelFileDescriptor
import android.provider.DocumentsContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.util.UUID
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.smartlearn.ai/app_launcher"
    private val PDF_CHANNEL = "com.smartlearn.ai/pdf_renderer"
    private val SAF_CHANNEL = "com.smartlearn.ai/saf_picker"
    private val REQUEST_CODE_OPEN_TREE = 40912

    private val pdfExecutor = Executors.newSingleThreadExecutor()
    private var pendingSafResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SAF_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickFolderDocuments" -> {
                    if (pendingSafResult != null) {
                        result.error("PICKER_BUSY", "A folder picker request is already active.", null)
                        return@setMethodCallHandler
                    }
                    pendingSafResult = result
                    try {
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            addFlags(Intent.FLAG_GRANT_PREFIX_URI_PERMISSION)
                        }
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, REQUEST_CODE_OPEN_TREE)
                    } catch (e: Exception) {
                        val res = pendingSafResult
                        pendingSafResult = null
                        res?.error("SAF_UNAVAILABLE", e.localizedMessage ?: "Unable to launch folder picker.", null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PDF_CHANNEL).setMethodCallHandler { call, result ->
            val filePath = call.argument<String>("filePath")
            when (call.method) {
                "getPageCount" -> {
                    if (filePath.isNullOrBlank()) {
                        result.error("INVALID_PATH", "PDF file path is missing", null)
                        return@setMethodCallHandler
                    }
                    pdfExecutor.execute {
                        var pfd: ParcelFileDescriptor? = null
                        var renderer: PdfRenderer? = null
                        try {
                            val file = File(filePath)
                            if (!file.exists()) {
                                runOnUiThread { result.error("NOT_FOUND", "PDF file not found", null) }
                                return@execute
                            }
                            pfd = ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
                            renderer = PdfRenderer(pfd)
                            val count = renderer.pageCount
                            runOnUiThread { result.success(count) }
                        } catch (e: Exception) {
                            runOnUiThread { result.error("PDF_ERROR", e.localizedMessage, null) }
                        } finally {
                            try {
                                renderer?.close()
                            } catch (_: Exception) {
                            }
                            try {
                                pfd?.close()
                            } catch (_: Exception) {
                            }
                        }
                    }
                }
                "renderPage" -> {
                    val pageIndex = call.argument<Int>("pageIndex") ?: 0
                    val widthPx = (call.argument<Int>("widthPx") ?: 1080).coerceIn(180, 2200)
                    if (filePath.isNullOrBlank()) {
                        result.error("INVALID_PATH", "PDF file path is missing", null)
                        return@setMethodCallHandler
                    }
                    pdfExecutor.execute {
                        var pfd: ParcelFileDescriptor? = null
                        var renderer: PdfRenderer? = null
                        var page: PdfRenderer.Page? = null
                        try {
                            val file = File(filePath)
                            if (!file.exists()) {
                                runOnUiThread { result.error("NOT_FOUND", "PDF file not found", null) }
                                return@execute
                            }
                            pfd = ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
                            renderer = PdfRenderer(pfd)
                            if (renderer.pageCount <= 0) {
                                runOnUiThread { result.error("EMPTY_PDF", "PDF has zero pages", null) }
                                return@execute
                            }
                            val safeIdx = pageIndex.coerceIn(0, renderer.pageCount - 1)
                            page = renderer.openPage(safeIdx)
                            val aspect = page.height.toFloat() / page.width.coerceAtLeast(1).toFloat()
                            val targetHeight = (widthPx * aspect).toInt().coerceIn(180, 3200)
                            val bitmap = Bitmap.createBitmap(widthPx, targetHeight, Bitmap.Config.ARGB_8888)
                            val canvas = Canvas(bitmap)
                            canvas.drawColor(Color.WHITE)
                            page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)

                            val baos = ByteArrayOutputStream()
                            bitmap.compress(Bitmap.CompressFormat.PNG, 95, baos)
                            bitmap.recycle()
                            val bytes = baos.toByteArray()
                            runOnUiThread { result.success(bytes) }
                        } catch (e: Exception) {
                            runOnUiThread { result.error("RENDER_FAILED", e.localizedMessage, null) }
                        } finally {
                            try {
                                page?.close()
                            } catch (_: Exception) {
                            }
                            try {
                                renderer?.close()
                            } catch (_: Exception) {
                            }
                            try {
                                pfd?.close()
                            } catch (_: Exception) {
                            }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            val packageName = call.argument<String>("packageName")

            when (call.method) {
                "isAppInstalled" -> {
                    if (packageName.isNullOrBlank()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    result.success(isPackageInstalled(packageName))
                }
                "areAppsInstalled" -> {
                    val packages = call.argument<List<String>>("packageNames") ?: emptyList()
                    val statusMap = mutableMapOf<String, Boolean>()
                    for (pkg in packages) {
                        if (pkg.isNotBlank()) {
                            statusMap[pkg] = isPackageInstalled(pkg)
                        }
                    }
                    result.success(statusMap)
                }
                "launchApp" -> {
                    if (packageName.isNullOrBlank()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    try {
                        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
                        val targetComponent = launchIntent?.component
                        if (launchIntent != null && targetComponent != null) {
                            // Explicit Intent targeting the resolved launchable activity component
                            val explicitIntent = Intent(Intent.ACTION_MAIN).apply {
                                addCategory(Intent.CATEGORY_LAUNCHER)
                                component = targetComponent
                                setPackage(packageName)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED)
                            }
                            startActivity(explicitIntent)
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    } catch (e: Exception) {
                        result.error("LAUNCH_FAILED", e.localizedMessage, null)
                    }
                }
                "openPlayStore" -> {
                    if (packageName.isNullOrBlank()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    val customUrl = call.argument<String>("playStoreUrl")?.trim()
                    val httpsUrl = if (!customUrl.isNullOrBlank() && customUrl.startsWith("https://play.google.com/store/apps/details")) {
                        customUrl
                    } else {
                        "https://play.google.com/store/apps/details?id=$packageName"
                    }
                    try {
                        // Open official Google Play listing URL via Google Play Store when available
                        val playStoreIntent = Intent(Intent.ACTION_VIEW, Uri.parse(httpsUrl)).apply {
                            setPackage("com.android.vending")
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(playStoreIntent)
                        result.success(true)
                    } catch (_: Exception) {
                        try {
                            val marketIntent = Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=$packageName")).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(marketIntent)
                            result.success(true)
                        } catch (_: Exception) {
                            try {
                                val webIntent = Intent(Intent.ACTION_VIEW, Uri.parse(httpsUrl)).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(webIntent)
                                result.success(true)
                            } catch (e3: Exception) {
                                result.error("PLAY_STORE_FAILED", e3.localizedMessage, null)
                            }
                        }
                    }
                }
                "isPlayStoreAvailable" -> {
                    val hasPlay = isPackageInstalled("com.android.vending")
                    if (hasPlay) {
                        result.success(true)
                    } else {
                        val marketIntent = Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=com.openai.chatgpt"))
                        val resolved = packageManager.resolveActivity(marketIntent, 0) != null
                        result.success(resolved)
                    }
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_CODE_OPEN_TREE) return

        val callback = pendingSafResult
        pendingSafResult = null
        if (callback == null) return

        val treeUri = data?.data
        if (resultCode != Activity.RESULT_OK || treeUri == null) {
            callback.success(emptyList<Map<String, Any>>())
            return
        }

        try {
            val takeFlags = (data.flags and Intent.FLAG_GRANT_READ_URI_PERMISSION)
            if (takeFlags != 0) {
                contentResolver.takePersistableUriPermission(treeUri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
        } catch (_: Exception) {
        }

        pdfExecutor.execute {
            try {
                val rootDocId = DocumentsContract.getTreeDocumentId(treeUri)
                val destRoot = File(cacheDir, "saf_imports/${UUID.randomUUID().toString().take(8)}")
                destRoot.mkdirs()

                val collected = mutableListOf<Map<String, Any>>()
                collectDocumentsFromTree(
                    treeUri = treeUri,
                    parentDocId = rootDocId,
                    relativePrefix = "",
                    destRoot = destRoot,
                    out = collected,
                    depth = 0,
                )
                runOnUiThread { callback.success(collected) }
            } catch (e: Exception) {
                runOnUiThread {
                    callback.error("SAF_READ_FAILED", e.localizedMessage ?: "Failed to read selected folder.", null)
                }
            }
        }
    }

    private fun collectDocumentsFromTree(
        treeUri: Uri,
        parentDocId: String,
        relativePrefix: String,
        destRoot: File,
        out: MutableList<Map<String, Any>>,
        depth: Int,
    ) {
        if (depth > 4 || out.size >= 150) return
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, parentDocId)
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_MIME_TYPE,
            DocumentsContract.Document.COLUMN_SIZE,
        )

        contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
            val idIdx = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_DOCUMENT_ID)
            val nameIdx = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_DISPLAY_NAME)
            val mimeIdx = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_MIME_TYPE)
            val sizeIdx = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_SIZE)

            while (cursor.moveToNext()) {
                if (out.size >= 150) break
                val docId = if (idIdx >= 0) cursor.getString(idIdx) else null
                val name = if (nameIdx >= 0) cursor.getString(nameIdx) else null
                val mime = if (mimeIdx >= 0) cursor.getString(mimeIdx) else ""
                val reportedSize = if (sizeIdx >= 0) cursor.getLong(sizeIdx) else 0L

                if (docId.isNullOrBlank() || name.isNullOrBlank()) continue

                if (mime == DocumentsContract.Document.MIME_TYPE_DIR) {
                    val nextPrefix = if (relativePrefix.isEmpty()) name else "$relativePrefix/$name"
                    collectDocumentsFromTree(treeUri, docId, nextPrefix, destRoot, out, depth + 1)
                } else {
                    val lower = name.lowercase()
                    val isSupported = mime == "application/pdf" ||
                        lower.endsWith(".pdf") ||
                        lower.endsWith(".docx") ||
                        lower.endsWith(".pptx")
                    if (!isSupported) continue
                    if (reportedSize > 100L * 1024L * 1024L) continue

                    val docUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                    val safeName = name.replace(Regex("[^a-zA-Z0-9._-]+"), "_")
                    val localFile = File(destRoot, "${out.size}_$safeName")
                    try {
                        contentResolver.openInputStream(docUri)?.use { input ->
                            FileOutputStream(localFile).use { output ->
                                input.copyTo(output)
                            }
                        }
                        if (localFile.exists() && localFile.length() > 0L && localFile.length() <= 100L * 1024L * 1024L) {
                            val rel = if (relativePrefix.isEmpty()) name else "$relativePrefix/$name"
                            out.add(
                                mapOf(
                                    "name" to name,
                                    "path" to localFile.absolutePath,
                                    "relativePath" to rel,
                                    "sizeBytes" to localFile.length(),
                                ),
                            )
                        }
                    } catch (_: Exception) {
                        // Skip unreadable single item gracefully without aborting folder import
                    }
                }
            }
        }
    }

    private fun isPackageInstalled(packageName: String): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.getPackageInfo(packageName, PackageManager.PackageInfoFlags.of(0))
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageInfo(packageName, 0)
            }
            true
        } catch (_: PackageManager.NameNotFoundException) {
            false
        } catch (_: Exception) {
            false
        }
    }

    override fun onDestroy() {
        pdfExecutor.shutdownNow()
        super.onDestroy()
    }
}
