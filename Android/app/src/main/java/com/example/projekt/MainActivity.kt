package com.example.projekt

import android.app.Activity
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Bundle
import android.widget.Button
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import androidx.compose.ui.unit.dp
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import org.json.JSONObject
import org.opencv.android.OpenCVLoader
import org.opencv.android.Utils
import org.opencv.core.Mat
import org.opencv.core.MatOfRect
import org.opencv.core.Point
import org.opencv.core.Rect
import org.opencv.core.Scalar
import org.opencv.imgproc.Imgproc
import org.opencv.objdetect.CascadeClassifier
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import kotlin.math.sqrt

class MainActivity : Activity(), SensorEventListener {
    private lateinit var imageView: ImageView
    private lateinit var sensorManager: SensorManager
    // Wykrywanie twarzy z OpenCV
    private var faceDetector: CascadeClassifier? = null
    // Oryginalny obrazek (z randomuser.me)
    private var original: Bitmap? = null
    // Czy twarz została wykryta?
    private var faceDetected = false
    private var processing = false
    // Czas od ostatniego potrząśnięcia
    private var lastShakeAt = 0L

    // Wynik wykrywania twarzy
    private data class DetectionResult(
        val bitmap: Bitmap,
        val faceCount: Int
    )

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        // Wyświetlenie obrazka
        imageView = ImageView(this).apply {
            adjustViewBounds = true
            scaleType = ImageView.ScaleType.FIT_CENTER
        }

        // Przycisk do wczytania losowego obrazka
        val loadButton = Button(this).apply {
            text = "Wczytaj losowy obrazek"
            setOnClickListener { loadRandomImage() }
            paddingBottom
        }

        val layout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = android.view.Gravity.CENTER
            setPadding(16, 16, 16, 16)

            // Obrazek, przycisk
            addView(
                imageView,
                LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    0,
                    1f
                )
            )
            addView(loadButton)

        }
        setContentView(layout)

        ViewCompat.setOnApplyWindowInsetsListener(layout) {view, insets ->
            val bottomInset = insets.getInsets(WindowInsetsCompat.Type.navigationBars()).bottom

            view.setPadding(
                layout.paddingLeft, layout.paddingTop,
                layout.paddingRight, layout.paddingBottom + bottomInset
            )
            insets
        }
        ViewCompat.requestApplyInsets(layout)

        sensorManager = getSystemService(SENSOR_SERVICE) as SensorManager
        if (!OpenCVLoader.initLocal()) {
            return
        }
        faceDetector = loadFaceDetector()
    }

    // Wczytanie pliku z kodem do wykrywania twarzy od OpenCV
    private fun loadFaceDetector(): CascadeClassifier? {
        return try {
            val facedet_file = File(cacheDir, "haarcascade_frontalface_default.xml")

            assets.open("haarcascade_frontalface_default.xml").use { input ->
                FileOutputStream(facedet_file).use { output ->
                    input.copyTo(output)
                }
            }

            CascadeClassifier(facedet_file.absolutePath)
                .takeUnless { it.empty() }
        } catch (e: Exception) {
            android.util.Log.e("OpenCV", "Nie wczytano pliku do wykrywania twarzy.", e)
            null
        }
    }

    // Wczytanie losowego obrazka z randomuser.me
    private fun loadRandomImage() {
        original = null  // Oryginalny obrazek zostanie nadpisany
        faceDetected = false  // Resetuje stan wykrycia twarrzy

        // Oddzielny wątek żeby nie lagować
        Thread {
            // Próba połączenia z API
            try {
                val apiConnection =
                    (URL("https://randomuser.me/api/?inc=name,picture")
                        .openConnection() as HttpURLConnection).apply {
                        connectTimeout = 15_000
                        readTimeout = 15_000
                    }

                val profile = apiConnection.inputStream.bufferedReader().use {
                    JSONObject(it.readText())
                        .getJSONArray("results")
                        .getJSONObject(0)
                }
                apiConnection.disconnect()

                // Obrazek profilowy
                val imageUrl =
                    profile.getJSONObject("picture").getString("large")
                // Pobranie obrazka
                val imageConnection =
                    (URL(imageUrl).openConnection() as HttpURLConnection).apply {
                        connectTimeout = 15_000
                        readTimeout = 20_000
                    }

                val bitmap = imageConnection.inputStream.use {
                    BitmapFactory.decodeStream(it)
                }
                imageConnection.disconnect()

                val downloadedBitmap =
                    requireNotNull(bitmap) { "Image could not be decoded" }

                // Wyświetlenie obrazka
                runOnUiThread {
                    original = downloadedBitmap
                    imageView.setImageBitmap(downloadedBitmap)
                }
            } catch (e: Exception) {
                android.util.Log.e("RandomUser", "Image load failed", e)
            }
        }.start()
    }

    // Przeszukanie obrazka w celu znalezienia twarzy
    private fun scanImage() {
        val bitmap = original ?: run {return}
        val detector = faceDetector ?: run {return}

        if (processing) return
        processing = true

        // Oddzielny wątek żeby nie lagować
        Thread {
            try {
                val result = detectFaces(bitmap, detector)

                faceDetected = result.faceCount > 0
                if (faceDetected) {
                    imageView.setImageBitmap(result.bitmap)
                } else {
                    imageView.setImageBitmap(bitmap)
                }
                processing = false
            } catch (e: Exception) {
                android.util.Log.e("OpenCV", "Detection failed", e)
                processing = false
            }
        }.start()
    }

    // Wykrywanie twarzy
    private fun detectFaces(
        bitmap: Bitmap,
        detector: CascadeClassifier
    ): DetectionResult {
        val rgba = Mat()
        val gray = Mat()
        val faces = MatOfRect()

        try {
            Utils.bitmapToMat(bitmap, rgba)
            Imgproc.cvtColor(rgba, gray, Imgproc.COLOR_RGBA2GRAY)
            detector.detectMultiScale(gray, faces)

            val found = faces.toArray()
            for (face: Rect in found) {
                Imgproc.rectangle(
                    rgba,
                    Point(face.x.toDouble(), face.y.toDouble()),
                    Point(
                        (face.x + face.width).toDouble(),
                        (face.y + face.height).toDouble()
                    ),
                    Scalar(0.0, 255.0, 0.0, 255.0),
                    4
                )
            }

            val output = Bitmap.createBitmap(
                bitmap.width,
                bitmap.height,
                Bitmap.Config.ARGB_8888
            )
            Utils.matToBitmap(rgba, output)
            return DetectionResult(output, found.size)
        } finally {
            rgba.release()
            gray.release()
            faces.release()
        }
    }

    // Wykrycie potrząśnięcia akcelerometrem
    override fun onSensorChanged(event: SensorEvent) {
        if (event.sensor.type != Sensor.TYPE_ACCELEROMETER) return

        val x = event.values[0]
        val y = event.values[1]
        val z = event.values[2]
        val acceleration = sqrt(x * x + y * y + z * z)
        val now = System.currentTimeMillis()

        // Wykryto ruch
        if (acceleration > 12f && now - lastShakeAt > 1200 && !processing) {
            lastShakeAt = now

            // Jęsli wykryto twarz, przełączenie na oryginalny obrazek
            if (faceDetected) {
                faceDetected = false
                original?.let { imageView.setImageBitmap(it) }
            // Jeśli nie wykryto twarzy, teraz się to zrobi
            } else {
                scanImage()
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    override fun onResume() {
        super.onResume()
        if (::sensorManager.isInitialized) {
            sensorManager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)?.let {
                sensorManager.registerListener(
                    this,
                    it,
                    SensorManager.SENSOR_DELAY_UI
                )
            }
        }
    }

    override fun onPause() {
        if (::sensorManager.isInitialized) {
            sensorManager.unregisterListener(this)
        }
        super.onPause()
    }
}
