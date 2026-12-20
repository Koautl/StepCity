class_name StepCityEconomyMonitor
extends RefCounted

## Development and live-ops economy diagnostics. It observes aggregate sources,
## sinks, balances, and price affordability without storing player identity.

signal anomaly_detected(code: String, details: Dictionary)
signal snapshot_created(snapshot: Dictionary)

const SCHEMA_VERSION := 1
const HISTORY_LIMIT := 60
const RESOURCE_NAMES := ["coins", "strides", "gems", "wood", "stone", "food", "happiness"]

var sources: Dictionary = {}
var sinks: Dictionary = {}
var starting_balances: Dictionary = {}
var ending_balances: Dictionary = {}
var transaction_count := 0
var period_started_at := 0
var snapshots: Array[Dictionary] = []

func start_period(balances: Dictionary, now_unix: int = 0) -> void:
	period_started_at = now_unix if now_unix > 0 else int(Time.get_unix_time_from_system())
	starting_balances = _sanitize_resources(balances)
	ending_balances = starting_balances.duplicate(true)
	sources.clear(); sinks.clear(); transaction_count = 0

func record_transaction(deltas: Dictionary, reason: String) -> void:
	transaction_count += 1
	for resource: String in deltas:
		if resource not in RESOURCE_NAMES: continue
		var amount := int(deltas[resource])
		ending_balances[resource] = maxi(0, int(ending_balances.get(resource, 0)) + amount)
		var target := sources if amount > 0 else sinks
		if not target.has(reason): target[reason] = {}
		target[reason][resource] = int(target[reason].get(resource, 0)) + absi(amount)

func close_period(now_unix: int = 0) -> Dictionary:
	var ended_at := now_unix if now_unix > 0 else int(Time.get_unix_time_from_system())
	var source_totals := _sum_categories(sources)
	var sink_totals := _sum_categories(sinks)
	var snapshot := {"started_at": period_started_at, "ended_at": ended_at, "duration_seconds": maxi(0, ended_at - period_started_at), "starting_balances": starting_balances.duplicate(true), "ending_balances": ending_balances.duplicate(true), "source_totals": source_totals, "sink_totals": sink_totals, "sources": sources.duplicate(true), "sinks": sinks.duplicate(true), "transaction_count": transaction_count, "health": _evaluate_health(source_totals, sink_totals)}
	snapshots.append(snapshot)
	while snapshots.size() > HISTORY_LIMIT: snapshots.pop_front()
	for anomaly: Dictionary in snapshot["health"].get("anomalies", []): anomaly_detected.emit(String(anomaly["code"]), anomaly)
	snapshot_created.emit(snapshot.duplicate(true)); return snapshot

func affordability(price: Dictionary, balances: Dictionary, income_per_hour: Dictionary = {}) -> Dictionary:
	var missing: Dictionary = {}; var hours: Dictionary = {}; var affordable := true
	for resource: String in price:
		var required := int(price[resource]); var available := int(balances.get(resource, 0)); var deficit := maxi(0, required - available)
		if deficit > 0:
			affordable = false; missing[resource] = deficit
			var rate := float(income_per_hour.get(resource, 0.0)); hours[resource] = -1.0 if rate <= 0 else float(deficit) / rate
	return {"affordable": affordable, "missing": missing, "estimated_hours": hours}

func price_index(catalog: Dictionary, reference_balances: Dictionary) -> Dictionary:
	var indexes: Dictionary = {}; var values: Array[float] = []
	for item_id: String in catalog:
		var cost: Dictionary = catalog[item_id].get("build_cost", {})
		var normalized := 0.0
		for resource: String in cost: normalized += float(cost[resource]) / float(maxi(1, int(reference_balances.get(resource, 1))))
		indexes[item_id] = normalized; values.append(normalized)
	values.sort(); return {"items": indexes, "median": values[values.size() / 2] if not values.is_empty() else 0.0, "minimum": values.front() if not values.is_empty() else 0.0, "maximum": values.back() if not values.is_empty() else 0.0}

func _evaluate_health(source_totals: Dictionary, sink_totals: Dictionary) -> Dictionary:
	var ratios: Dictionary = {}; var anomalies: Array[Dictionary] = []
	for resource: String in RESOURCE_NAMES:
		var source := int(source_totals.get(resource, 0)); var sink := int(sink_totals.get(resource, 0)); var ratio := float(sink) / float(maxi(1, source)); ratios[resource] = ratio
		if source > 100 and ratio < 0.25: anomalies.append({"code": "low_sink_ratio", "resource": resource, "ratio": ratio})
		if sink > 100 and ratio > 3.0: anomalies.append({"code": "high_sink_ratio", "resource": resource, "ratio": ratio})
	return {"ratios": ratios, "anomalies": anomalies, "healthy": anomalies.is_empty()}

func _sum_categories(categories: Dictionary) -> Dictionary:
	var totals: Dictionary = {}
	for reason: String in categories:
		for resource: String in categories[reason]: totals[resource] = int(totals.get(resource, 0)) + int(categories[reason][resource])
	return totals

func _sanitize_resources(input: Dictionary) -> Dictionary:
	var safe: Dictionary = {}
	for resource: String in RESOURCE_NAMES: safe[resource] = maxi(0, int(input.get(resource, 0)))
	return safe

func serialize() -> Dictionary: return {"schema_version": SCHEMA_VERSION, "snapshots": snapshots.duplicate(true), "current": {"sources": sources.duplicate(true), "sinks": sinks.duplicate(true), "starting_balances": starting_balances.duplicate(true), "ending_balances": ending_balances.duplicate(true), "transaction_count": transaction_count, "period_started_at": period_started_at}}
func restore(data: Dictionary) -> Dictionary:
	snapshots = data.get("snapshots", []).duplicate(true) if data.get("snapshots", []) is Array else []; var current: Dictionary = data.get("current", {}); sources = current.get("sources", {}).duplicate(true); sinks = current.get("sinks", {}).duplicate(true); starting_balances = current.get("starting_balances", {}).duplicate(true); ending_balances = current.get("ending_balances", {}).duplicate(true); transaction_count = int(current.get("transaction_count", 0)); period_started_at = int(current.get("period_started_at", 0)); return {"ok": true}
