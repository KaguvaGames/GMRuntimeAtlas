/// Does the atlases' waiting work, a few milliseconds per step
// a second one was made while this one was deactivated
if (instance_number(obj_atlas_worker) > 1 && instance_find(obj_atlas_worker, 0) != id) { instance_destroy(); exit; }
var _list = __atlas_system().atlases;
for (var _i = array_length(_list) - 1; _i >= 0; _i--) atlas_update(_list[_i]);
