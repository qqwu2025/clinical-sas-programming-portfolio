
/*===================================================================
 Program    : setup.sas
 Study      : STUDY01
 Purpose    : Define project paths, assign SAS libraries,  
 			  and load shared formats and macros
 Input      : macros/formats.sas, macros/udf_macro.sas 
 Output     : Project macro variables, library assignments,
 			  user-defined formats and macros
 Author     : Jane Wu
 Created    : 2026-12-09
====================================================================*/
options nomprint nomlogic nosymbolgen nodate nonumber;

/* Step 1: Root project path */
%let root = /home/u64163495/Project;
%let outdir = &root./output;

/* Step 2: Project libraries */
libname raw  "&root./raw_data";
libname sdtm "&root./sdtm";
libname adam "&root./adam";

/* Step 3: Load shared macros and formats */
%include "&root./macros/formats.sas";
%include "&root./macros/udf_macro.sas";

%put NOTE: >>> Project setup complete;
%put NOTE: >>> Project root: &root.;
%put NOTE: >>> Output directory: &outdir.;
