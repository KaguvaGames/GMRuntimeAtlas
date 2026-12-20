"""Writes the project files of the measurement project (tests/measure/project)."""
import os, sys
here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(here, '..', '..', 'tools'))
from make_project import project
project(os.path.join(here, 'project'), 'GMRuntimeAtlasMeasure', {'scr_measure': 'Measure', 'scr_probe': 'Measure'}, {'obj_measure': ('Measure', False)}, {'rm_measure': ['obj_measure']},
        sys.argv[1] if len(sys.argv) > 1 else None, datafiles=['strip64.png', 'one.png'], options_names=('GMQRCode', 'GMRuntimeAtlasMeasure'))
