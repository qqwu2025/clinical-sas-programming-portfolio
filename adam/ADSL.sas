/*===================================================================
 Program      : adsl.sas
 Study        : STUDY01
 Purpose      : Create the ADaM Subject-Level Analysis Dataset (ADSL)
                to support efficacy and safety analyses.
 Input        : SDTM.DM, SDTM.EX, SDTM.DS
 Output       : ADAM.ADSL
 Structure    : Subject-Level Analysis Dataset (ADSL)
 Standard     : Based on CDISC ADaMIG v1.3
 Reference    : Statistical Analysis Plan (SAP)
 Method       : Merge subject-level data and derive treatment variables,
                analysis population flags, and study-related dates.
 Software     : SAS 9.4
 Author       : Jane Wu
 Created      : 2026-12-09
===================================================================*/

%include "/home/u64163495/Project/setup.sas";   
                                     
/* Step 1 Summarize EX by subject */;
proc sql;
    create table EX_SUM as
    select
        USUBJID,
        min(input(EXSTDTC, yymmdd10.)) as TRTSDT format=date9.,
        max(input(EXENDTC, yymmdd10.)) as TRTEDT format=date9.,
        count(*) as EXRECS,
        sum(case
                when not missing(EXTRT) then 1
                else 0
            end) as TREAT_RECS
    from SDTM.EX
    group by USUBJID;
quit;

/* Step 2: Select the final disposition record per subject */
proc sort data=SDTM.DS out=DS_SORT;
    by USUBJID descending DSSTDTC;
run;
data DS_LAST;
    set DS_SORT;
    by USUBJID descending DSSTDTC;

    if first.USUBJID;
    EOSDT = input(DSSTDTC, yymmdd10.);
    format EOSDT date9.;

    length EOSSTT $12;
    if DSDECOD = "COMPLETED" then EOSSTT = "COMPLETED";
    else EOSSTT = "DISCONTINUED";
    keep USUBJID EOSDT EOSSTT DSDECOD;
run;

/* Step 3: Sort input datasets for the subject-level merge */
proc sort data=SDTM.DM out=DM_SORT; by USUBJID; run;
proc sort data=EX_SUM; by USUBJID; run;
proc sort data=DS_LAST; by USUBJID; run;

/* Step 4: Create ADSL */
data ADaM.ADSL;
    merge DM_SORT(in=IN_DM) EX_SUM DS_LAST;
    by USUBJID;
    if IN_DM;

    length TRT01P TRT01A $200 ITTFL SAFFL $1;
    /* Treatment variables */
    TRT01P = ARM;
    TRT01A = ACTARM;

    /* Randomized population */
    if not missing(ARMCD) then ITTFL = "Y";

    /* Safety population:
       Include Drug A and Placebo if treatment was administered */
    if TREAT_RECS > 0 then SAFFL = "Y";

    label
        TRT01P = "Planned Treatment for Period 01"
        TRT01A = "Actual Treatment for Period 01"
        TRTSDT = "Date of First Exposure to Treatment"
        TRTEDT = "Date of Last Exposure to Treatment"
        EOSDT  = "End of Study Date"
        EOSSTT = "End of Study Status"
        ITTFL  = "Intent-to-Treat Population Flag"
        SAFFL  = "Safety Population Flag";

    format TRTSDT TRTEDT EOSDT date9.;
    drop DOMAIN TREAT_RECS EXRECS;
run;

*** QC ***;
/* Check ADSL structure and variable attributes */
proc contents data=ADaM.ADSL varnum; run;

/* Check number of records and unique subjects */
proc sql;
    select count(*) as ADSL_Records,
        count(distinct USUBJID) as Unique_Subjects
    from ADaM.ADSL;
quit;

/* Check population flags */
proc freq data=ADaM.ADSL;
    tables ITTFL SAFFL EOSSTT/ missing;
run;

/* Check planned versus actual treatment */
proc freq data=ADaM.ADSL;
    tables TRT01P*TRT01A arm*ARMCD/ missing list;
run;

/* Check treatment dates */
proc means data=ADaM.ADSL n nmiss min max;
    var TRTSDT TRTEDT EOSDT;
run;

/* Check date consistency and missing values */
proc sql;
    select
        sum(missing(TRTSDT)) as Missing_TRTSDT,
        sum(missing(TRTEDT)) as Missing_TRTEDT,
        sum(missing(EOSDT)) as Missing_EOSDT,
        sum(TRTSDT > TRTEDT) as Invalid_Treatment_Dates,
        sum(EOSDT < TRTSDT) as Invalid_EOS_Dates,
        sum(EOSDT ne TRTEDT) as EOS_Treatment_Date_Mismatches
    from ADaM.ADSL;
quit;

