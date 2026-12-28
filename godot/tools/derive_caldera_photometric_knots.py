#!/usr/bin/env python3
"""Reproduce six source-only physical luminance calibration knots.
The caller supplies the official CIE CSV (not bundled or downloaded here).
CIE 2019, CIE spectral luminous efficiency for photopic vision, DOI
10.25039/CIE.DS.dktna2s3, CC BY-SA 4.0. Derived numeric data also credited
under CC BY-SA 4.0; this is a model, not measured volcanic temperature.
"""
import argparse,hashlib,json,pathlib,numpy as np
p=argparse.ArgumentParser();p.add_argument('official_csv');p.add_argument('--out');a=p.parse_args();path=pathlib.Path(a.official_csv);raw=path.read_bytes();assert hashlib.md5(raw).hexdigest()=='f389958555461a7d9a7562145e8ca9c0';assert hashlib.sha256(raw).hexdigest()=='ee5d5d17922ae645d4af52cacf6a50bdb9385749f9d2181ca312eb2b08febac2'
t=np.loadtxt(path,delimiter=',');assert t.shape==(471,2) and np.array_equal(t[:,0],np.arange(360,831)) and int(t[:,0].sum())==280245 and abs(t[:,1].sum()-106.8569171011719)<1e-8
lam=t[:,0]*1.e-9;v=t[:,1];h=6.62607015e-34;c=299792458.;k=1.380649e-23;eps=.85;km=683.
def luminance(tc):
 return eps*km*np.trapezoid(2*h*c*c/lam**5/np.expm1(h*c/(lam*k*(tc+273.15)))*v,lam)
x=np.arange(1000,1251,50);y=np.array([luminance(t) for t in x]);samples=np.arange(1000,1251);actual=np.array([luminance(t) for t in samples]);interpolated=np.exp(np.interp(samples,x,np.log(y)));report={'source_cie_doi':'10.25039/CIE.DS.dktna2s3','source_sha256':hashlib.sha256(raw).hexdigest(),'source_md5':hashlib.md5(raw).hexdigest(),'source_table_license':'CIE 2019, CC BY-SA 4.0; https://creativecommons.org/licenses/by-sa/4.0/','model':'Planck spectral radiance integrated against CIE V(lambda) 360–830nm, 1nm, 683 lm/W; graybody emissivity 0.85 assumed, no measured lava','emissivity_assumption':eps,'temperature_c':x.tolist(),'luminance_nit_model':y.tolist(),'max_log_interpolation_relative_error_vs_1nm_integral':float(np.max(np.abs(interpolated/actual-1.0))),'raw_table_not_distributed':True}
output=json.dumps(report,indent=2)+'\n';print(output,end='');
if a.out:pathlib.Path(a.out).write_text(output)
