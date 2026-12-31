extends RefCounted
# This stores only the isolated native pilot, never web/account data.
const MAGIC := "NÉVORAI-AURORA-PILOT-SAVE"
const MAX_BYTES := 65536
var path:String
var status:="Sin guardar"
var writable:=true
func _init(file_path:String)->void:
 path=file_path
func _read(file_path:String,validator:Callable)->Dictionary:
 if not FileAccess.file_exists(file_path):return {}
 var f:=FileAccess.open(file_path,FileAccess.READ)
 if f==null or f.get_length()<=0 or f.get_length()>MAX_BYTES:return {}
 var envelope:Variant=bytes_to_var(f.get_buffer(f.get_length()))
 f.close()
 if typeof(envelope)!=TYPE_DICTIONARY or envelope.get("magic")!=MAGIC:return {}
 var raw:Variant=envelope.get("payload")
 var digest:Variant=envelope.get("sha256")
 if typeof(raw)!=TYPE_PACKED_BYTE_ARRAY or typeof(digest)!=TYPE_STRING:return {}
 if raw.size()<=0 or raw.size()>MAX_BYTES:return {}
 var h:=HashingContext.new()
 h.start(HashingContext.HASH_SHA256);h.update(raw)
 if h.finish().hex_encode()!=digest:return {}
 var data:Variant=bytes_to_var(raw)
 if typeof(data)!=TYPE_DICTIONARY or not validator.call(data):return {}
 return data
func load_state(validator:Callable)->Dictionary:
 var main:=_read(path,validator)
 var spare:=_read(path+".bak",validator)
 if not main.is_empty():
  status="Partida local recuperada"
  return main
 if not spare.is_empty():
  status="Copia local recuperada"
  return spare
 if FileAccess.file_exists(path) or FileAccess.file_exists(path+".bak"):
  writable=false
  status="Guardado dañado · conservado"
 else:
  status="Partida local nueva"
 return {}
func _atomic_write(file_path:String,data:Dictionary,validator:Callable)->bool:
 var payload:=var_to_bytes(data)
 var h:=HashingContext.new()
 h.start(HashingContext.HASH_SHA256);h.update(payload)
 var envelope:=var_to_bytes({"magic":MAGIC,"payload":payload,"sha256":h.finish().hex_encode()})
 if envelope.size()>MAX_BYTES:return false
 var tmp:=file_path+".tmp"
 var f:=FileAccess.open(tmp,FileAccess.WRITE)
 if f==null:return false
 f.store_buffer(envelope);f.flush()
 var err:=f.get_error();f.close()
 if err!=OK or _read(tmp,validator).is_empty():return false
 # Same-directory rename replaces atomically where the platform supports it.
 # Never remove the valid old save first.
 if DirAccess.rename_absolute(tmp,file_path)!=OK:return false
 return not _read(file_path,validator).is_empty()
func commit(data:Dictionary,validator:Callable)->bool:
 if not writable:return false
 if not validator.call(data):
  status="No se pudo guardar"
  return false
 if not _atomic_write(path,data,validator):
  status="No se pudo guardar"
  return false
 # Mirror exactly the committed state; the primary is already durably flushed.
 var mirrored:=_atomic_write(path+".bak",data,validator)
 status="Guardado local" if mirrored else "Guardado local · copia pendiente"
 return true
