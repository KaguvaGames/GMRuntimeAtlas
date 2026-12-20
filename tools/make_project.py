"""Writes the .yy / .yyp files of a small GameMaker project from a description (never gm-cli resourcetool).

Used by tools/make_demo_yy.py (the demo) and tests/measure/make.py (the measurements). It writes only .yy and .yyp files
and the options; the .gml, .vsh and .fsh files beside them are written by hand and never touched.
"""
import json, os, shutil

def yy(value, indent=0):
    """GameMaker's JSON: a comma after every item."""
    pad = '  ' * (indent + 1)
    if isinstance(value, dict):
        if not value: return '{}'
        return '{\n' + ''.join(f'{pad}{json.dumps(k)}:{yy(v, indent + 1)},\n' for k, v in value.items()) + '  ' * indent + '}'
    if isinstance(value, list):
        if not value: return '[]'
        return '[\n' + ''.join(f'{pad}{yy(v, indent + 1)},\n' for v in value) + '  ' * indent + ']'
    return json.dumps(value)

def write(path, value):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8', newline='\n') as f: f.write(yy(value))

def folder(path): return {'name': path.split('/')[-1], 'path': f'folders/{path}.yy'}

EVENTS = {'Create_0': (0, 0), 'Destroy_0': (1, 0), 'CleanUp_0': (12, 0), 'Step_0': (3, 0), 'Step_1': (3, 1), 'Step_2': (3, 2),
          'Draw_0': (8, 0), 'Draw_64': (8, 64), 'Draw_72': (8, 72), 'Draw_73': (8, 73), 'Draw_75': (8, 75), 'Draw_77': (8, 77), 'Other_60': (7, 60), 'Other_62': (7, 62)}

def project(root, name, scripts, objects, rooms, options_from, shaders=(), datafiles=(), options_names=None, size=(1280, 720), colour=4280295456):
    """scripts: {name: folder}; objects: {name: (folder, persistent)}; rooms: {name: [objects]}; shaders: {name: folder}"""
    resources, folders = [], set()
    def add(kind, n): resources.append({'id': {'name': n, 'path': f'{kind}/{n}/{n}.yy'}})
    def use(f):
        parts = f.split('/')
        for i in range(len(parts)): folders.add('/'.join(parts[:i + 1]))
        return folder(f)
    for n, f in scripts.items():
        add('scripts', n)
        write(f'{root}/scripts/{n}/{n}.yy', {'$GMScript': 'v1', '%Name': n, 'isCompatibility': False, 'isDnD': False, 'name': n, 'parent': use(f), 'resourceType': 'GMScript', 'resourceVersion': '2.0'})
    for n, f in dict(shaders).items():
        add('shaders', n)
        write(f'{root}/shaders/{n}/{n}.yy', {'$GMShader': '', '%Name': n, 'name': n, 'parent': use(f), 'resourceType': 'GMShader', 'resourceVersion': '2.0', 'type': 1})
    for n, (f, persistent) in objects.items():
        add('objects', n)
        events = [e[:-4] for e in sorted(os.listdir(f'{root}/objects/{n}')) if e.endswith('.gml')]
        write(f'{root}/objects/{n}/{n}.yy', {
            '$GMObject': '', '%Name': n,
            'eventList': [{'$GMEvent': 'v1', '%Name': '', 'collisionObjectId': None, 'eventNum': EVENTS[e][1], 'eventType': EVENTS[e][0], 'isDnD': False, 'name': '', 'resourceType': 'GMEvent', 'resourceVersion': '2.0'} for e in events],
            'managed': True, 'name': n, 'overriddenProperties': [], 'parent': use(f), 'parentObjectId': None, 'persistent': persistent,
            'physicsAngularDamping': 0.1, 'physicsDensity': 0.5, 'physicsFriction': 0.2, 'physicsGroup': 1, 'physicsKinematic': False, 'physicsLinearDamping': 0.1,
            'physicsObject': False, 'physicsRestitution': 0.1, 'physicsSensor': False, 'physicsShape': 1, 'physicsShapePoints': [], 'physicsStartAwake': True,
            'properties': [], 'resourceType': 'GMObject', 'resourceVersion': '2.0', 'solid': False, 'spriteId': None, 'spriteMaskId': None, 'visible': True})
    view = {'hborder': 32, 'hport': size[1], 'hspeed': -1, 'hview': size[1], 'inherit': False, 'objectId': None, 'vborder': 32, 'visible': False, 'vspeed': -1, 'wport': size[0], 'wview': size[0], 'xport': 0, 'xview': 0, 'yport': 0, 'yview': 0}
    for n, objs in rooms.items():
        add('rooms', n)
        path = f'rooms/{n}/{n}.yy'
        inst = [f'inst_{n.upper()}_{i}' for i in range(len(objs))]
        write(f'{root}/{path}', {
            '$GMRoom': 'v1', '%Name': n, 'creationCodeFile': '', 'inheritCode': False, 'inheritCreationOrder': False, 'inheritLayers': False,
            'instanceCreationOrder': [{'name': i, 'path': path} for i in inst], 'isDnd': False,
            'layers': [
                {'$GMRInstanceLayer': '', '%Name': 'Instances', 'depth': 0, 'effectEnabled': True, 'effectType': None, 'gridX': 32, 'gridY': 32, 'hierarchyFrozen': False, 'inheritLayerDepth': False, 'inheritLayerSettings': False, 'inheritSubLayers': True, 'inheritVisibility': True,
                 'instances': [{'$GMRInstance': 'v4', '%Name': i, 'colour': 4294967295, 'frozen': False, 'hasCreationCode': False, 'ignore': False, 'imageIndex': 0, 'imageSpeed': 1.0, 'inheritCode': False, 'inheritedItemId': None, 'inheritItemSettings': False, 'isDnd': False, 'name': i,
                                'objectId': {'name': o, 'path': f'objects/{o}/{o}.yy'}, 'properties': [], 'resourceType': 'GMRInstance', 'resourceVersion': '2.0', 'rotation': 0.0, 'scaleX': 1.0, 'scaleY': 1.0, 'x': 0.0, 'y': 0.0} for i, o in zip(inst, objs)],
                 'layers': [], 'name': 'Instances', 'properties': [], 'resourceType': 'GMRInstanceLayer', 'resourceVersion': '2.0', 'userdefinedDepth': False, 'visible': True},
                {'$GMRBackgroundLayer': '', '%Name': 'Background', 'animationFPS': 30.0, 'animationSpeedType': 0, 'colour': colour, 'depth': 100, 'effectEnabled': True, 'effectType': None, 'gridX': 32, 'gridY': 32, 'hierarchyFrozen': False, 'hspeed': 0.0, 'htiled': False, 'inheritLayerDepth': False, 'inheritLayerSettings': False, 'inheritSubLayers': True, 'inheritVisibility': True, 'layers': [], 'name': 'Background', 'properties': [], 'resourceType': 'GMRBackgroundLayer', 'resourceVersion': '2.0', 'spriteId': None, 'stretch': False, 'userdefinedAnimFPS': False, 'userdefinedDepth': False, 'visible': True, 'vspeed': 0.0, 'vtiled': False, 'x': 0, 'y': 0}],
            'name': n, 'parent': use('Demo/Rooms'), 'parentRoom': None,
            'physicsSettings': {'inheritPhysicsSettings': False, 'PhysicsWorld': False, 'PhysicsWorldGravityX': 0.0, 'PhysicsWorldGravityY': 10.0, 'PhysicsWorldPixToMetres': 0.1},
            'resourceType': 'GMRoom', 'resourceVersion': '2.0', 'roomSettings': {'Height': size[1], 'inheritRoomSettings': False, 'persistent': False, 'Width': size[0]}, 'sequenceId': None,
            'views': [dict(view) for _ in range(8)],
            'viewSettings': {'clearDisplayBuffer': True, 'clearViewBackground': False, 'enableViews': False, 'inheritViewSettings': False}, 'volume': 1.0})
    if options_from:
        old, new = options_names
        for d, _, files in os.walk(options_from):
            for file in files:
                if not file.endswith('.yy'): continue
                target = os.path.join(root, 'options', os.path.relpath(d, options_from), file)
                os.makedirs(os.path.dirname(target), exist_ok=True)
                text = open(os.path.join(d, file), encoding='utf-8').read().replace(old, new).replace(old.lower(), new.lower())
                open(target, 'w', encoding='utf-8', newline='\n').write(text)
    write(f'{root}/{name}.yyp', {
        '$GMProject': 'v1', '%Name': name,
        'AudioGroups': [{'$GMAudioGroup': 'v1', '%Name': 'audiogroup_default', 'exportDir': '', 'name': 'audiogroup_default', 'resourceType': 'GMAudioGroup', 'resourceVersion': '2.0', 'targets': -1}],
        'configs': {'children': [], 'name': 'Default'}, 'defaultScriptType': 0,
        'Folders': [{'$GMFolder': '', '%Name': f.split('/')[-1], 'folderPath': f'folders/{f}.yy', 'name': f.split('/')[-1], 'resourceType': 'GMFolder', 'resourceVersion': '2.0'} for f in sorted(folders)],
        'ForcedPrefabProjectReferences': [],
        'IncludedFiles': [{'$GMIncludedFile': '', '%Name': f, 'CopyToMask': -1, 'filePath': 'datafiles', 'name': f, 'resourceType': 'GMIncludedFile', 'resourceVersion': '2.0'} for f in datafiles],
        'isEcma': False, 'LibraryEmitters': [], 'MetaData': {'IDEVersion': '2024.14.4.222'}, 'name': name, 'resources': resources,
        'resourceType': 'GMProject', 'resourceVersion': '2.0',
        'RoomOrderNodes': [{'roomId': {'name': n, 'path': f'rooms/{n}/{n}.yy'}} for n in rooms], 'templateType': 'game',
        'TextureGroups': [{'$GMTextureGroup': '', '%Name': 'Default', 'autocrop': True, 'border': 2, 'compressFormat': 'bz2', 'customOptions': '', 'directory': '', 'groupParent': None, 'isScaled': True, 'loadType': 'default', 'mipsToGenerate': 0, 'name': 'Default', 'resourceType': 'GMTextureGroup', 'resourceVersion': '2.0', 'targets': -1}]})
