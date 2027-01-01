extends RefCounted
## Extensible institutional registry for NÉVORAI Aurora.
## Derives all civic metrics strictly from live simulation state — never fabricated numbers.
## Designed so future institutions (bank, clinic, security, civil_protection,
## fire_service, education, spaceport) register with differentiated responsibilities.

const CIVIC_STAGE_LABELS := {
 "idle": "Sin iniciar",
 "requested": "Solicitada (Oren en ruta)",
 "hauling": "Transporte al depósito (3 u.)",
 "stocked": "En depósito (Maia en camino)",
 "delivering": "Traslado al taller (3 u.)",
 "complete": "Completada (3/3 instaladas)",
}

const COMMISSION_STAGE_LABELS := {
 "idle": "Disponible tras reparar taller",
 "ordered": "Encargado (base en tránsito)",
 "foundation": "Base instalada (1/2)",
 "roof_loaded": "Cubierta en camino (1/2)",
 "complete": "Terminado (2/2)",
}

const GARDEN_STAGE_LABELS := {
 "empty": "Vacío",
 "planted": "Sembrado",
 "sprout": "Brote",
 "flower": "Floración",
 "mature": "Listo para cosechar",
 "harvested": "Cosechado",
}

const EMERGENCY_PHASE_LABELS := {
 "idle": "Disponible en clínica",
 "responding": "Nara en camino",
 "waiting": "Nara esperando al paciente",
 "returning": "Nara regresando a clínica",
}

static func catalog() -> Array[Dictionary]:
 return [
  {"id": "city_hall", "name": "Ayuntamiento de Aurora", "status": "active", "officer": "Elena Solís", "responsibility": "Gobierno local, censo real de ciudad y solicitudes de obra municipal"},
  {"id": "clinic", "name": "Clínica de Lúmina", "status": "active", "officer": "Nara", "responsibility": "Salud ciudadana, recuperación de fatiga y despacho médico presencial"},
  {"id": "bank", "name": "Banco de Aurora", "status": "planned", "officer": "", "responsibility": "Tesorería municipal, crédito y reservas de Vélix"},
  {"id": "security", "name": "Seguridad Cívica", "status": "planned", "officer": "", "responsibility": "Vigilancia de corredores y respuesta de orden local"},
  {"id": "civil_protection", "name": "Protección Civil", "status": "planned", "officer": "", "responsibility": "Alertas climáticas, refugios y coordinación ante impactos"},
  {"id": "fire_service", "name": "Bomberos de Aurora", "status": "planned", "officer": "", "responsibility": "Prevención y control de incendios urbanos y forestales"},
  {"id": "education", "name": "Educación y Archivo", "status": "planned", "officer": "", "responsibility": "Formación de oficios y memoria histórica de la ciudad"},
  {"id": "spaceport", "name": "Aeropuerto Espacial", "status": "planned", "officer": "", "responsibility": "Logística orbital y enlaces de larga distancia"},
 ]

static func get_institution(id: String) -> Dictionary:
 for row in catalog():
  if row.id == id:
   return row.duplicate(true)
 return {}

static func city_snapshot(state, world_refs: Dictionary) -> Dictionary:
 var weather_node = world_refs.get("weather")
 var emergency_node = world_refs.get("emergency")
 var civic: Dictionary = state.civic_snapshot()
 var works: Dictionary = state.work_snapshot()
 var commission: Dictionary = state.commission_snapshot()
 var fabrication: Dictionary = state.fabrication_snapshot()
 var resident: Dictionary = state.resident_snapshot()
 var player_health: Dictionary = state.health_snapshot("player")
 var sair_health: Dictionary = state.health_snapshot("sair")
 var impact_q: Dictionary = state.impact_quest_snapshot()
 var hall: Dictionary = state.city_hall_snapshot()
 var weather_name: String = weather_node.weather_name if is_instance_valid(weather_node) else "Despejado"
 var rain_strength: float = float(weather_node.rain_strength) if is_instance_valid(weather_node) else 0.0
 var emergency_phase: String = emergency_node.phase if is_instance_valid(emergency_node) else "idle"
 var emergency_dispatches: int = int(emergency_node.dispatch_count) if is_instance_valid(emergency_node) else 0
 var emergency_completed: int = int(emergency_node.completed_count) if is_instance_valid(emergency_node) else 0
 var meteorite_impacted: bool = state.state.has("meteorite")
 var garden_stage: String = state.garden_stage()
 var garden_growth_pct: int = roundi(float(state.state.garden.growth) / 10.0)

 var needs: Array[String] = []
 if civic.stage == "idle":
  needs.append("Reparar el taller municipal (solicitable aquí sin costo).")
 elif civic.stage != "complete":
  needs.append("Obra municipal en curso: %s (%d/3 u.)." % [CIVIC_STAGE_LABELS.get(civic.stage, civic.stage), civic.installed])
 if player_health.condition == "fatigued" or sair_health.condition == "fatigued":
  needs.append("Atención médica requerida (fatiga activa en distrito).")
 if not works.built:
  needs.append("Refugio del bosque pendiente de restauración.")
 if meteorite_impacted and impact_q.stage != "recorded":
  needs.append("Cráter de impacto pendiente de registro con T-07.")
 if civic.stage == "complete" and commission.stage == "idle":
  needs.append("Pabellón del Mirador disponible con Maia en el taller (20 Vélix).")
 if needs.is_empty():
  needs.append("Sin necesidades urgentes pendientes en el distrito.")

 var active_names: Array[String] = []
 var planned_names: Array[String] = []
 for row in catalog():
  if row.status == "active":
   active_names.append(row.name)
  else:
   planned_names.append(row.name)

 return {
  "weather_name": weather_name,
  "rain_strength": rain_strength,
  "credits": int(state.state.credits),
  "market_stock": float(state.state.local_market_stock),
  "sair_goal": String(resident.goal),
  "sair_supply": int(resident.supply),
  "civic": civic,
  "works": works,
  "commission": commission,
  "fabrication": fabrication,
  "garden_stage": garden_stage,
  "garden_growth_pct": garden_growth_pct,
  "player_health": player_health,
  "sair_health": sair_health,
  "emergency_phase": emergency_phase,
  "emergency_dispatches": emergency_dispatches,
  "emergency_completed": emergency_completed,
  "meteorite_impacted": meteorite_impacted,
  "impact_quest_stage": String(impact_q.stage),
  "city_hall": hall,
  "needs": needs,
  "active_institutions": active_names,
  "planned_institutions": planned_names,
 }

static func format_report(snap: Dictionary, compact := false) -> String:
 var civic: Dictionary = snap.civic
 var works: Dictionary = snap.works
 var comm: Dictionary = snap.commission
 var ph: Dictionary = snap.player_health
 var sh: Dictionary = snap.sair_health
 var civic_txt: String = CIVIC_STAGE_LABELS.get(civic.stage, String(civic.stage))
 var shelter_txt := "Restaurado" if works.built else "Pendiente (%d mad / %d pie)" % [works.wood, works.stone]
 var comm_txt: String = COMMISSION_STAGE_LABELS.get(comm.stage, String(comm.stage))
 var em_txt: String = EMERGENCY_PHASE_LABELS.get(snap.emergency_phase, String(snap.emergency_phase))
 var health_txt := "Explorador %d%% · Sair %d%%" % [ph.vitality, sh.vitality]
 var need_line: String = snap.needs[0] if not snap.needs.is_empty() else "Sin pendientes."
 if compact:
  return "Clima: %s · Mercado: %.2f/80 · Saldo: %d VÉL\nObra taller: %s (%d/3)\nRefugio: %s · Pabellón: %s\nClínica: %s · %s\nPrioridad: %s" % [
   snap.weather_name, snap.market_stock, snap.credits,
   civic_txt, civic.installed,
   shelter_txt, comm_txt,
   em_txt, health_txt,
   need_line,
  ]
 var lines: Array[String] = [
  "CIUDAD · Clima: %s · Mercado: %.2f/80 u. · Explorador: %d Vélix" % [snap.weather_name, snap.market_stock, snap.credits],
  "OBRA MUNICIPAL (TALLER) · %s · Stock depósito: %d · En tránsito: %d" % [civic_txt, civic.stock, civic.collector + civic.builder],
  "OTRAS OBRAS · Refugio: %s · Pabellón: %s · Huerto: %s" % [shelter_txt, comm_txt, GARDEN_STAGE_LABELS.get(snap.garden_stage, snap.garden_stage)],
  "SERVICIOS ACTIVOS · Clínica: %s (%d atenciones) · %s" % [em_txt, ph.treatments + sh.treatments, health_txt],
  "NECESIDAD PRIORITARIA · %s" % need_line,
  "INSTITUCIONES · Activas: %s | Planificadas: %d" % [", ".join(snap.active_institutions), snap.planned_institutions.size()],
 ]
 return "\n".join(lines)
