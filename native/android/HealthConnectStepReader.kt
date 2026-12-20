package com.stepcity.health

import android.content.Context
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.request.AggregateRequest
import androidx.health.connect.client.time.TimeRangeFilter
import java.time.LocalDate
import java.time.ZoneId

/**
 * Native service used by the future Godot Android plugin.
 * Permission UI belongs in the Activity/plugin layer; this class owns only
 * availability and aggregate reads.
 */
class HealthConnectStepReader(private val context: Context) {
    val requiredPermissions: Set<String> = setOf(
        HealthPermission.getReadPermission(StepsRecord::class)
    )

    val isAvailable: Boolean
        get() = HealthConnectClient.getSdkStatus(context) ==
            HealthConnectClient.SDK_AVAILABLE

    private val client: HealthConnectClient by lazy {
        HealthConnectClient.getOrCreate(context)
    }

    suspend fun hasReadPermission(): Boolean {
        if (!isAvailable) return false
        val granted = client.permissionController.getGrantedPermissions()
        return granted.containsAll(requiredPermissions)
    }

    suspend fun dailySteps(day: LocalDate, zoneId: ZoneId): Long {
        check(isAvailable) { "Health Connect is unavailable on this device" }
        val start = day.atStartOfDay(zoneId).toInstant()
        val end = day.plusDays(1).atStartOfDay(zoneId).toInstant()
        val response = client.aggregate(
            AggregateRequest(
                metrics = setOf(StepsRecord.COUNT_TOTAL),
                timeRangeFilter = TimeRangeFilter.between(start, end)
            )
        )
        return maxOf(0L, response[StepsRecord.COUNT_TOTAL] ?: 0L)
    }
}

