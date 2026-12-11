
/*=============================================================
  Program:  DS.sas 
  Purpose:  Create the SDTM Disposition (DS) domain from the 
  		    CDISC raw demographic data according to study mapping
  		    specifications
  Study:    STUDY01 
  Domain:   DS - Disposition
  Input:    RAW_DS
  Output:   SDTM.DS
  Standard: CDISC SDTM Implementation Guide (SDTMIG v3.4)
  Author:   Jane Wu
  Created:  2026-12-07
===============================================================*/

%include "/home/u64163495/Project/setup.sas";

/* Step 1: Sort source data */
proc sort data=raw.raw_ds out=work.raw_ds_s;
    by USUBJID DSSTDTC;
run;
/* Step 2: Create SDTM DS */
data sdtm.ds;
	retain STUDYID DOMAIN USUBJID DSSEQ DSTERM DSDECOD DSCAT DSSTDTC;
    length USUBJID $40 DOMAIN $2 DSSEQ 8;
    set work.raw_ds_s;
    by USUBJID;

    /* Domain abbreviation */
    DOMAIN = "DS";
    /* Sequence number within subject */
    if first.USUBJID then DSSEQ = 0;
    DSSEQ + 1;

    /* Preserve source disposition variables */
    DSTERM  = strip(DSTERM);
    DSDECOD = strip(DSDECOD);
    DSCAT   = strip(DSCAT);
    DSSTDTC = strip(DSSTDTC);

    /* Variable labels */
    label
        STUDYID = "Study Identifier"
        DOMAIN  = "Domain Abbreviation"
        USUBJID = "Unique Subject Identifier"
        DSSEQ   = "Sequence Number"
        DSTERM  = "Reported Term for the Disposition Event"
        DSDECOD = "Standardized Disposition Term"
        DSCAT   = "Category for Disposition Event"
        DSSTDTC = "Start Date/Time of Disposition Event";
    keep STUDYID DOMAIN USUBJID DSSEQ DSTERM DSDECOD DSCAT DSSTDTC;
run;

proc contents data=SDTM.DS varnum; run;

*** QC ***;
/* Check dataset structure */
proc contents data=sdtm.ds varnum;
run;
/* Check total records and unique subjects */
proc sql;
    select
        count(*) as Total_Records,
        count(distinct USUBJID) as Unique_Subjects,
        count(distinct DSSEQ) as Unique_DSSEQ_Values
    from sdtm.ds;
quit;
/* Check DSSEQ */
proc freq data=sdtm.ds;
    tables DSSEQ domain/ missing;
run;
/* Check disposition events */
proc freq data=sdtm.ds;
    tables DSCAT*DSDECOD DSTERM DSSTDTC / missing list;
run;
/*  Check subject-level duplicates */
proc sort data=sdtm.ds out=ds_check nodupkey dupout=ds_dup;
    by STUDYID USUBJID DSSEQ;
run;
proc sql;
    select count(*) as Duplicate_Records
    from work.ds_dup;
quit;

/* Check missing values */
proc means data=sdtm.ds n nmiss;
run;

/* Check duplicate subject and sequence combinations */
proc sql;
    select USUBJID, DSSEQ, count(*) as Count
    from sdtm.ds
    group by USUBJID, DSSEQ
    having count(*) > 1;
quit;

proc sql;
    select
        sum(missing(DOMAIN)) as Missing_DOMAIN,
        sum(missing(STUDYID)) as Missing_STUDYID,
        sum(missing(USUBJID)) as Missing_USUBJID,
        sum(missing(DSCAT)) as Missing_DSCAT,
        sum(missing(DSDECOD)) as Missing_DSDECOD,
        sum(missing(DSTERM)) as Missing_DSTERM,
        sum(missing(DSSTDTC)) as Missing_DSSTDTC
    from sdtm.ds;
quit;





 