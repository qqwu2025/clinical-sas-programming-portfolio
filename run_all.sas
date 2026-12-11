/*===================================================================
 Program      : run_all.sas
 Study        : STUDY01
 Purpose      : Master driver for end-to-end clinical programming
 Input        : project SAS programs
 Output       : Synthetic raw datasets, SDTM datasets, 
 				ADaM datasets, and final TLF outputs 
 Author       : Jane Wu
 Created      : 2026-12-09
====================================================================*/

/* ------------------------------------------------------------------- */
/* Step 0: Project setup                                                */
/* ------------------------------------------------------------------- */

%include "/home/u64163495/Project/setup.sas";

/* ------------------------------------------------------------------- */
/* Step 1: GENERATE SYNTHETIC RAW CLINICAL DATA                                          */
/* ------------------------------------------------------------------- */

%put NOTE: >>> Starting raw clinical data generation;

%include "&root./raw_data/create_raw_data.sas";

%put NOTE: >>> Raw clinical data generation complete;

/* ------------------------------------------------------------------- */
/* Step 2: SDTM domain development                                          */
/* ------------------------------------------------------------------- */

%put NOTE: >>> Starting SDTM programming;

%include "&root./sdtm/dm.sas";
%include "&root./sdtm/ex.sas";
%include "&root./sdtm/ds.sas";
%include "&root./sdtm/ae.sas";
%include "&root./sdtm/lb.sas";
%include "&root./sdtm/vs.sas";

%put NOTE: >>> SDTM programming complete;

/* ------------------------------------------------------------------- */
/* Step 3: ADaM datasets development                             */
/* ------------------------------------------------------------------- */

%put NOTE: >>> Starting ADaM programming;

%include "&root./adam/adsl.sas";
%include "&root./adam/adae.sas";
%include "&root./adam/adlb.sas";
%include "&root./adam/advs.sas";

%put NOTE: >>> ADaM programming complete;

/* ------------------------------------------------------------------- */
/* Step 4: Tables production                                      */
/* ------------------------------------------------------------------- */

%put NOTE: >>> Starting Tables production;

%include "&root./tables/table01_demog.sas";
%include "&root./tables/table02_baseline.sas";
%include "&root./tables/table03_teae_soc_pt.sas";
%include "&root./tables/table04_primary_efficacy.sas";

%put NOTE: >>> Tables production complete;

/* ------------------------------------------------------------------- */
/* Step 5: Listings production                                               */
/* ------------------------------------------------------------------- */

%put NOTE: >>> Starting Listings production;

%include "&root./listings/listing01_teae.sas";
%include "&root./listings/listing02_sae.sas";

%put NOTE: >>> Listings production complete;

/* ------------------------------------------------------------------- */
/* Step 6: Figures production                                               */
/* ------------------------------------------------------------------- */
%put NOTE: >>> Starting Figures production;

%include "&root./figures/fig01_hba1c_over_time.sas";
%include "&root./figures/fig02_hba1c_ancova.sas";
%include "&root./figures/fig03_teae_by_pt.sas";
%include "&root./figures/fig04_sysbp_over_time.sas";

%put NOTE: >>> Figures production complete;

/* End of master driver */
%put NOTE: ================================================;
%put NOTE: >>> STUDY01 PRODUCTION PROGRAMS FINISHED;
%put NOTE: >>> Review SAS log for errors and warnings;
%put NOTE: >>> Output directory: &outdir.;
%put NOTE: ================================================;
