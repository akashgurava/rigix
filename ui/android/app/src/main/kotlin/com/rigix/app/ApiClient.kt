package com.rigix.app

import com.rigix.app.api.apis.DefaultApi
import com.rigix.app.api.models.ClientOs
import com.rigix.app.api.models.ClientPlatform
import com.rigix.app.api.models.ErrorBody
import com.rigix.app.api.models.HealthResponse
import com.squareup.moshi.JsonAdapter
import com.squareup.moshi.JsonDataException
import com.squareup.moshi.JsonEncodingException
import com.squareup.moshi.Moshi
import com.squareup.moshi.kotlin.reflect.KotlinJsonAdapterFactory
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.Interceptor
import okhttp3.OkHttpClient
import okhttp3.logging.HttpLoggingInterceptor
import retrofit2.Call
import retrofit2.Retrofit
import retrofit2.converter.moshi.MoshiConverterFactory
import java.io.IOException
import java.lang.reflect.Type
import java.net.SocketTimeoutException
import java.util.UUID

/**
 * Configuration for [ApiClient], defaulting to the Rigix server endpoint.
 *
 * @property baseUrl Base URL of the Rigix server.
 * @property sessionId Client session identifier sent in `X-Session-Id`.
 * @property clientPlatform Platform identifier sent in `X-Client-Platform`.
 * @property clientOs Host operating system identifier sent in `X-Client-Os`.
 * @property clientVersion Application version sent in `X-Client-Version`.
 */
data class ApiClientConfig(
    val baseUrl: String = DEFAULT_BASE_URL,
    val sessionId: String = UUID.randomUUID().toString(),
    val clientPlatform: ClientPlatform = ClientPlatform.android,
    val clientOs: ClientOs = ClientOs.android,
    val clientVersion: String = "0.1.0",
) {
    /** Default configuration constants for [ApiClientConfig]. */
    companion object {
        /** Default Rigix server base URL. */
        const val DEFAULT_BASE_URL = "http://192.168.1.2:8978"
    }
}

/**
 * Shared Retrofit + OkHttp + Moshi client for communicating with the Rigix server.
 *
 * @property config Client configuration for base URL and mandatory headers.
 * @param baseHttpClient Base [OkHttpClient] instance to extend with header interception.
 * @param ioDispatcher [CoroutineDispatcher] used for executing blocking network calls.
 */
class ApiClient(
    val config: ApiClientConfig = ApiClientConfig(),
    baseHttpClient: OkHttpClient = OkHttpClient(),
    private val ioDispatcher: CoroutineDispatcher = Dispatchers.IO,
) {
    private val headerInterceptor =
        Interceptor { chain ->
            val request =
                chain
                    .request()
                    .newBuilder()
                    .header("X-Client-Platform", config.clientPlatform.value)
                    .header("X-Client-Os", config.clientOs.value)
                    .header("X-Client-Version", config.clientVersion)
                    .header("X-Session-Id", config.sessionId)
                    .build()
            chain.proceed(request)
        }

    private val loggingInterceptor =
        HttpLoggingInterceptor().apply {
            level = if (BuildConfig.DEBUG) HttpLoggingInterceptor.Level.BASIC else HttpLoggingInterceptor.Level.NONE
        }

    private val httpClient: OkHttpClient =
        baseHttpClient
            .newBuilder()
            .addInterceptor(headerInterceptor)
            .addInterceptor(loggingInterceptor)
            .build()

    private val moshi: Moshi =
        Moshi
            .Builder()
            .add(StrictFailOnUnknownFactory)
            .addLast(KotlinJsonAdapterFactory())
            .build()

    private val errorBodyAdapter = moshi.adapter(ErrorBody::class.java)

    private val retrofit: Retrofit =
        Retrofit
            .Builder()
            .baseUrl(config.baseUrl.trimEnd('/') + "/")
            .client(httpClient)
            .addConverterFactory(MoshiConverterFactory.create(moshi))
            .build()

    /**
     * Creates a Retrofit service implementation for [serviceClass].
     *
     * @param serviceClass Retrofit service interface class.
     * @return Generated Retrofit service implementation.
     */
    fun <T> create(serviceClass: Class<T>): T = retrofit.create(serviceClass)

    /**
     * Creates a Retrofit service implementation for [T].
     *
     * @return Generated Retrofit service implementation.
     */
    inline fun <reified T : Any> create(): T = create(T::class.java)

    /**
     * Builds a `/api/health` Retrofit [Call] populated from [config], keeping callers
     * free of manual mandatory-header unpacking.
     *
     * @param api Generated [DefaultApi] service instance.
     * @return Configured Retrofit [Call] for `/api/health`.
     */
    fun healthCall(api: DefaultApi): Call<HealthResponse> =
        api.healthHandler(
            xSessionId = config.sessionId,
            xClientPlatform = config.clientPlatform,
            xClientOs = config.clientOs,
            xClientVersion = config.clientVersion,
        )

    /**
     * Executes a Retrofit [call] on [ioDispatcher] and maps failures to typed [ApiError].
     *
     * @param call Retrofit [Call] to execute.
     * @return Deserialized response body [T].
     * @throws ApiError.HttpError on non-2xx responses.
     * @throws ApiError.TimeoutError on socket/read/connect timeouts.
     * @throws ApiError.NetworkError on transport/connectivity failures.
     * @throws ApiError.ParseError on schema/JSON deserialization failures.
     */
    suspend fun <T> execute(call: Call<T>): T =
        withContext(ioDispatcher) {
            try {
                val response = call.execute()
                if (!response.isSuccessful) {
                    val rawBody = response.errorBody()?.string()
                    val parsedErrorBody =
                        rawBody?.takeIf { it.isNotBlank() }?.let { raw ->
                            runCatching { errorBodyAdapter.fromJson(raw) }.getOrNull()
                        }
                    throw ApiError.HttpError(response.code(), rawBody, parsedErrorBody)
                }
                response.body() ?: throw ApiError.ParseError("Empty response body")
            } catch (err: ApiError) {
                throw err
            } catch (err: JsonDataException) {
                throw ApiError.ParseError("Invalid response payload", err)
            } catch (err: JsonEncodingException) {
                throw ApiError.ParseError("Malformed JSON response", err)
            } catch (err: SocketTimeoutException) {
                throw ApiError.TimeoutError("Request timed out", err)
            } catch (err: IOException) {
                throw ApiError.NetworkError("Network request failed", err)
            }
        }

    private object StrictFailOnUnknownFactory : JsonAdapter.Factory {
        override fun create(
            type: Type,
            annotations: MutableSet<out Annotation>,
            moshi: Moshi,
        ): JsonAdapter<*>? = moshi.nextAdapter<Any>(this, type, annotations)?.failOnUnknown()
    }
}
