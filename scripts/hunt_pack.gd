extends RefCounted
# Server decisions at 5 Hz. Movement, damage, cooldowns and replication stay in hunt().
const BARRIERS:=["wall","panel","window","door","rail","tent"]
const BLOCKERS:=8|16|256|1
var delay:=0.
var clock:=0.

static func hear(game,source:Vector3,radius:float,ttl:float):
	for unit in game.enemies.get_children():
		var range_m:=radius*(1.2 if unit.archetype=="blind" else 1.)
		if unit.position.distance_squared_to(source)>range_m*range_m: continue
		unit.noise=source
		unit.alert=ttl

static func obstruction(unit,point:Vector3,mask:int):
	var from:Vector3=unit.global_position+Vector3.UP*(.49 if unit.archetype=="crawler" else .93)
	var ray:=PhysicsRayQueryParameters3D.create(from,point+Vector3.UP*.88,mask,[unit.get_rid()])
	return unit.get_world_3d().direct_space_state.intersect_ray(ray).get("collider")

static func usable(wall)->bool:
	return is_instance_valid(wall) and wall.is_inside_tree() and not wall.is_queued_for_deletion() and wall.has_meta("structure") and wall.structure_type in BARRIERS and wall.state.hp>0 and not wall.state.get("open",false)

static func breach(game,unit,point:Vector3):
	if unit.position.distance_squared_to(point)>324.: return null
	var first=obstruction(unit,point,256)
	if not usable(first): return null
	if first.structure_type=="tent": return first
	var best=first
	var cost:=INF
	var toward:Vector3=unit.position.direction_to(point)
	for part in game.structures.get_children():
		if not usable(part) or part.position.distance_squared_to(first.position)>31.: continue
		if absf(part.position.y-first.position.y)>1.6: continue
		var dist:float=unit.position.distance_to(part.position)
		if dist>unit.position.distance_to(point)+1.: continue
		var score:float=dist+float(part.state.hp)*.035+2.*(1.-toward.dot(unit.position.direction_to(part.position)))
		if part.structure_type=="door": score-=1.6
		if score>=cost: continue
		if part!=first and obstruction(unit,part.position,256)!=part: continue
		best=part
		cost=score
	return best

func sense(game,unit,ids:Array,sky):
	var best:=INF
	var seen:=-1
	var sound_score:=0.
	var heard:=Vector3.ZERO
	var blind:bool=unit.archetype=="blind"
	for id in ids:
		var p=game.session.get_player(id)
		var offset:Vector3=p.position-unit.position
		var dist:=offset.length()
		var speech:float=game.quiet.heard(unit,id,sky.rain_strength,blind)
		if speech>sound_score:
			sound_score=speech
			heard=game.quiet.traces[id].at
		if dist>42.: continue
		var radius:float=game.hearing.get(id,0.)*(1.19 if blind else 1.)*(1.-.27*sky.rain_strength)
		var can_see:bool=not blind and dist<(13. if p.is_crouching else 26.) and (dist<5. or (-unit.basis.z).dot(offset.normalized())>-.22)
		if not can_see and radius<dist: continue
		var blocker=obstruction(unit,p.position,BLOCKERS)
		if blocker: radius*=.61
		if radius>dist and radius-dist>sound_score:
			sound_score=radius-dist
			heard=p.position
		if not can_see or blocker: continue
		var score:float=dist/game.scent_multiplier(p.position,unit.position)
		if unit.archetype=="mother" and not game.companion(id): score*=.68
		if id==unit.focus_id: score*=.82
		if score<best:
			best=score
			seen=id
	unit.focus_id=seen
	if seen>=0:
		unit.noise=game.session.get_player(seen).position
		unit.alert=4.6
	elif sound_score>0.:
		unit.noise=heard
		unit.alert=3.7 if not blind else 5.2

func plan(game,ids:Array,dt:float):
	clock+=dt
	delay-=dt
	if delay>0.: return
	delay=.20
	var hunters:=game.enemies.get_children() as Array
	var sky=game.forest.get_node("Sky")
	var groups:={}
	for unit in hunters:
		unit.route=""
		sense(game,unit,ids,sky)
		if unit.focus_id<0: continue
		if not groups.has(unit.focus_id): groups[unit.focus_id]=[]
		groups[unit.focus_id].append(unit)
	for unit in hunters:
		var previous=unit.breach_target
		unit.breach_target=null
		if unit.focus_id<0:
			# Pass the last sighting, never a live position through a wall.
			if unit.alert<.65 and unit.archetype!="blind":
				for peer in hunters:
					if peer.focus_id<0 or peer.position.distance_squared_to(unit.position)>196.: continue
					unit.noise=peer.noise
					unit.alert=2.4
					break
			if unit.alert<=0.: continue
			unit.route="search"
			var wall=breach(game,unit,unit.noise)
			if wall:
				# Allow one sustained attempt. A silent base eventually loses aggro.
				if previous!=wall: unit.alert=maxf(unit.alert,8.)
				unit.route="siege"
				unit.breach_target=wall
				unit.waypoint=wall.position
			continue
		var p=game.session.get_player(unit.focus_id)
		var dist:float=p.position.distance_to(unit.position)
		if dist<3.2 or unit.archetype in ["watcher","screamer"]: continue
		var squad:Array=groups[unit.focus_id]
		var rank:=squad.find(unit)
		if rank>0 and dist>4. and dist<21.:
			var lead:Vector3=squad[0].position
			var lateral:Vector3=lead.direction_to(p.position).cross(Vector3.UP).normalized()
			var side:=1. if rank%2 else -1.
			var wide:=minf(4.4,dist*.45)
			unit.waypoint=p.position+side*lateral*wide+p.basis.z*minf(2.,wide*.42)
			unit.route="flank"
			if clock>=unit.commit_until and clock>=unit.next_commit:
				unit.commit_until=clock+2.25
				unit.next_commit=clock+4.6
			if clock<unit.commit_until and dist<8.: unit.route="press"
		elif unit.archetype in ["shadow","crawler","scout"] and dist>7. and dist<16.:
			if unit.next_ambush<=clock:
				unit.hide_until=clock+1.65
				unit.next_ambush=clock+10.
			if clock<unit.hide_until:
				var watched:bool=(-p.basis.z).dot(p.position.direction_to(unit.position))>.54
				if watched:
					unit.route="wait"
				else:
					unit.route="ambush"
					unit.waypoint=p.position+p.basis.z*1.3
					unit.hide_until=minf(unit.hide_until,clock+.72)
		if unit.route=="flank" and obstruction(unit,unit.waypoint,24|256):
			unit.route="press"
