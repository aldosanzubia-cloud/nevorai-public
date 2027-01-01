extends Node3D
## Original nonmusical electric-motor and rolling foley. Presentation only.
## Two monophonic spatial loops; no save data, input, or driving authority.
const ROOT:="res://assets/audio/"
const MOTOR=preload(ROOT+"rover_motor_v49.wav")
const ROLL=preload(ROOT+"rover_rolling_v49.wav")
const GAINS:=[0.0,.44,.78]
const MOTOR_DB:=-10.0
const ROLL_DB:=-13.0
var motor:AudioStreamPlayer3D
var rolling:AudioStreamPlayer3D
var motor_gain:=0.0
var roll_gain:=0.0
var motor_pitch:=.74
var roll_pitch:=.70
var observed_speed:=0.0
var reverse:=false

func _ready()->void:
 name="RoverFoley"
 motor=_voice("ElectricDrive",MOTOR,Vector3(0,.48,.42))
 rolling=_voice("RollingTyres",ROLL,Vector3(0,.20,0))

func _voice(label:String,stream:AudioStreamWAV,offset:Vector3)->AudioStreamPlayer3D:
 var p:=AudioStreamPlayer3D.new()
 p.name=label
 p.position=offset
 var loop:AudioStreamWAV=stream.duplicate()
 loop.loop_mode=AudioStreamWAV.LOOP_FORWARD
 loop.loop_begin=0
 loop.loop_end=roundi(loop.get_length()*loop.mix_rate)
 p.stream=loop
 p.unit_size=3.0
 p.max_distance=22.0
 p.max_polyphony=1
 p.max_db=0.0
 p.volume_db=-80.0
 add_child(p)
 return p

func stop_now()->void:
 observed_speed=0.0
 reverse=false
 motor_gain=0.0
 roll_gain=0.0
 motor_pitch=.74
 roll_pitch=.70
 for voice in [motor,rolling]:
  if is_instance_valid(voice):
   voice.stop()
   voice.volume_db=-80.0
 if is_instance_valid(motor):motor.pitch_scale=motor_pitch
 if is_instance_valid(rolling):rolling.pitch_scale=roll_pitch

func step_sources(dt:float,speed:float,signed_speed:float,riding:bool,mode:int,audible:bool)->void:
 if not is_instance_valid(motor) or not is_instance_valid(rolling):return
 if mode<=0 or mode>=GAINS.size():
  stop_now()
  return
 observed_speed=clampf(speed,0.0,5.62) if riding and is_finite(speed) else 0.0
 reverse=riding and is_finite(signed_speed) and signed_speed<-.10
 # Derived only from observed translation of the actual rover (not stick input).
 # Stopped or blocked wheels wind down, and parked rover remains silent.
 var movement:=smoothstep(.05,5.5,observed_speed)
 var motor_target:=.0 if observed_speed<=.05 else .14+.86*movement
 var roll_target:=movement
 motor_gain=move_toward(motor_gain,motor_target,dt*2.6)
 roll_gain=move_toward(roll_gain,roll_target,dt*2.6)
 var target_pitch:=.74+.68*movement
 if reverse:target_pitch*=.92
 motor_pitch=move_toward(motor_pitch,target_pitch,dt*1.8)
 roll_pitch=move_toward(roll_pitch,.70+.55*movement,dt*1.8)
 _apply(motor,motor_gain,motor_pitch,MOTOR_DB,mode,audible)
 _apply(rolling,roll_gain,roll_pitch,ROLL_DB,mode,audible)

func _apply(voice:AudioStreamPlayer3D,gain:float,pitch:float,base_db:float,mode:int,audible:bool)->void:
 voice.pitch_scale=pitch
 if gain<=.003:
  if voice.playing:voice.stop()
  voice.volume_db=-80.0
  return
 voice.volume_db=base_db+linear_to_db(maxf(.0001,gain*GAINS[mode]))
 if audible:
  if not voice.playing:voice.play()
 elif voice.playing:voice.stop()
