"""Writes the project files (.yy, .yyp) of source/GMRuntimeAtlas_gml. The code files are written by hand."""
import os, re
from make_project import project, write, folder
here = os.path.dirname(os.path.abspath(__file__))
root = os.path.join(here, '..', 'source', 'GMRuntimeAtlas_gml').replace('\\', '/')
web = 17179869216                 # HTML5 and nothing else
name = 'GMRuntimeAtlasWeb'
functions = {'runtime_atlas_web_test': 3, 'runtime_atlas_web_share': 11, 'runtime_atlas_web_detach': 2}
lib = 'GMRuntimeAtlas'
scripts = {s: lib for s in ('GMRuntimeAtlas', 'GMRuntimeAtlas_core', 'GMRuntimeAtlas_packer', 'GMRuntimeAtlas_pages', 'GMRuntimeAtlas_atlas', 'GMRuntimeAtlas_file')}
for s in ('scr_atlas_demo', 'scr_atlas_autotest'):
    if os.path.exists(f'{root}/scripts/{s}/{s}.gml'): scripts[s] = 'Demo/Scripts'
objects = {'obj_atlas_worker': (lib, True), 'obj_atlas_demo': ('Demo/Objects', False)}
options = os.path.join(here, '..', '..', 'GMQRCode', 'source', 'GMQRCode_gml', 'options')
project(root, 'GMRuntimeAtlas', scripts, objects, {'rm_atlas_demo': ['obj_atlas_demo']}, None if os.path.exists(f'{root}/options') else options,
        shaders={s: lib for s in ('shd_atlas_copy', 'shd_atlas_clear', 'shd_atlas_profile')}, options_names=('GMQRCode', 'GMRuntimeAtlas'))
source = open(f'{root}/extensions/{name}/{name}.js', encoding='utf-8').read()
for f, n in functions.items():
    assert len(re.search(r'function ' + f + r'\(([^)]*)\)', source).group(1).split(',')) == n, f
entry = {'$GMExtension': '', '%Name': name, 'androidactivityinject': None, 'androidclassname': '', 'androidcodeinjection': '', 'androidinject': None, 'androidmanifestinject': None, 'androidPermissions': [], 'androidProps': False, 'androidsourcedir': '',
    'author': 'Kaguva Games', 'classname': '', 'copyToTargets': web, 'description': '', 'exportToGame': True, 'extensionVersion': '1.0.0',
    'files': [{'$GMExtensionFile': 'v1', '%Name': '', 'constants': [], 'copyToTargets': web, 'filename': name + '.js', 'final': '',
        'functions': [{'$GMExtensionFunction': '', '%Name': f, 'argCount': 0, 'args': [2] * n, 'documentation': '', 'externalName': f, 'help': '', 'hidden': True, 'kind': 5, 'name': f, 'resourceType': 'GMExtensionFunction', 'resourceVersion': '2.0', 'returnType': 2} for f, n in functions.items()],
        'init': '', 'kind': 5, 'name': '', 'origname': '', 'ProxyFiles': [], 'resourceType': 'GMExtensionFile', 'resourceVersion': '2.0', 'uncompress': False, 'usesRunnerInterface': False}],
    'gradleinject': None, 'hasConvertedCodeInjection': True, 'helpfile': '', 'HTML5CodeInjection': '', 'html5Props': False, 'IncludedResources': [], 'installdir': '', 'iosCocoaPodDependencies': '', 'iosCocoaPods': '', 'ioscodeinjection': '', 'iosdelegatename': '', 'iosplistinject': None, 'iosProps': False, 'iosSystemFrameworkEntries': [], 'iosThirdPartyFrameworkEntries': [],
    'license': '', 'maccompilerflags': '', 'maclinkerflags': '', 'macsourcedir': '', 'name': name, 'options': [], 'optionsFile': 'options.json', 'packageId': '', 'parent': folder(lib), 'productId': '', 'resourceType': 'GMExtension', 'resourceVersion': '2.0', 'sourcedir': '', 'supportedTargets': -1,
    'tvosclassname': None, 'tvosCocoaPodDependencies': '', 'tvosCocoaPods': '', 'tvoscodeinjection': '', 'tvosdelegatename': None, 'tvosmaccompilerflags': '', 'tvosmaclinkerflags': '', 'tvosplistinject': None, 'tvosProps': False, 'tvosSystemFrameworkEntries': [], 'tvosThirdPartyFrameworkEntries': []}
write(f'{root}/extensions/{name}/{name}.yy', entry)
yyp = f'{root}/GMRuntimeAtlas.yyp'
text = open(yyp, encoding='utf-8').read()
text = text.replace('"resources":[\n', '"resources":[\n    {"id":{"name":"%s","path":"extensions/%s/%s.yy",},},\n' % (name, name, name), 1)
open(yyp, 'w', encoding='utf-8', newline='\n').write(text)
