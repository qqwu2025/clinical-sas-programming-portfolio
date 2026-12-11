/*===================================================================
 Program      : lb.sas
 Study        : STUDY01
 Purpose      : Create the SDTM Laboratory (LB) domain
                from raw clinical trial data.
 Domain       : LB - laboratory test
 Input        : RAW.RAW_LB
 Output       : SDTM.LB
 Standard     : Based on CDISC SDTMIG v3.4
 Method       : Standardize laboratory test codes, results and units;
                derive study days and sequence numbers.
 Software     : SAS 9.4
 Author       : Jane Wu
 Created      : 2026-12-09
===================================================================*/

%include "/home/u64163495/Project/setup.sas";

proc contents data=raw.raw_lb varnum;run;

/* Step 1: Define laboratory reference ranges */
data lb_ref;
    length LBTESTCD $8 LBSTRESU $10;
    input LBTESTCD $ LBLOW LBHIGH LBSTRESU $;
    datalines;
HBA1C 4.0 5.6 %
GLUC  70  99  mg/dL
;
run;
/* Step 2: Sort and merge to raw data */
proc sort data=RAW.raw_LB out=raw_LB_s; by LBTESTCD; run;
proc sort data=lb_ref; by LBTESTCD; run;
data raw.raw_LB;
    merge raw_LB_s(in=a) lb_ref;
    by LBTESTCD;
    if a;
run;

proc sort data=raw.raw_LB out=raw_LB; by USUBJID VISITNUM LBTESTCD; run;
/* Step 3: Create SDTM LB */
data LB;
    length DOMAIN $2 LBCAT $20 LBSTRESC $20
           LBSTRESU $10 LBNRIND $10;
    set raw_LB;
    by USUBJID VISITNUM LBTESTCD;

    DOMAIN = "LB";
    LBCAT = "CHEMISTRY";

    /* Standardize laboratory results */
    if not missing(LBORRES) then do;
        LBSTRESN = input(strip(LBORRES), ?? best32.);
        LBSTRESC = strip(put(LBSTRESN, best12.));
        LBSTRESU = LBORRESU;

        /* Derive reference range indicator */
        if LBSTRESN < LBLOW then LBNRIND = "LOW";
        else if LBSTRESN > LBHIGH then LBNRIND = "HIGH";
        else LBNRIND = "NORMAL";
    end;
    else do;
        call missing(LBSTRESC, LBSTRESN, LBSTRESU, LBNRIND);
    end;

    /* Assign sequence number within subject */
    retain LBSEQ;
    if first.USUBJID then LBSEQ = 0;
    LBSEQ + 1;
    drop LBLOW LBHIGH;
run;

proc sort data=RAW.raw_LB out=raw_LB_s; by USUBJID VISITNUM LBTESTCD; run;
data SDTM.LB;
	retain STUDYID DOMAIN USUBJID LBSEQ LBTESTCD LBTEST LBCAT
           VISITNUM VISIT LBDTC LBORRES LBORRESU
           LBSTRESC LBSTRESN LBSTRESU LBNRIND;
    length USUBJID $40 DOMAIN $2 LBCAT $20 LBSTRESC $20
           LBSTRESU $10 LBNRIND $10;

    /* Initialize hash lookup */
    if _N_ = 1 then do;
        declare hash h(dataset:'lb_ref');
        h.defineKey('LBTESTCD');
        h.defineData('LBLOW', 'LBHIGH');
        h.defineDone();
    end;

    /* Read raw laboratory data */
    set raw_LB_s;
    by USUBJID VISITNUM LBTESTCD;

    DOMAIN = "LB";
    LBCAT = "CHEMISTRY";
    /* Assign LBSEQ within subject */
    if first.USUBJID then LBSEQ = 0;
    LBSEQ + 1;
    /* Lookup reference ranges */
    call missing(LBLOW, LBHIGH);
    rc = h.find();

    /* Standardize laboratory results */
    if not missing(LBORRES) then do;
        LBSTRESN = input(strip(LBORRES), ?? best32.);
        LBSTRESC = strip(put(LBSTRESN, best12.));
        LBSTRESU = LBORRESU;
        if rc = 0 then do;
            if LBSTRESN < LBLOW then LBNRIND = "LOW";
            else if LBSTRESN > LBHIGH then LBNRIND = "HIGH";
            else LBNRIND = "NORMAL";
        end;
        else call missing(LBNRIND);
    end;
    else do;
        call missing(LBSTRESC, LBSTRESN, LBSTRESU, LBNRIND);
    end;
    drop LBLOW LBHIGH rc;
        label
        STUDYID  = "Study Identifier"
        DOMAIN   = "Domain Abbreviation"
        USUBJID  = "Unique Subject Identifier"
        LBSEQ    = "Sequence Number"
        LBTESTCD = "Lab Test or Examination Short Name"
        LBTEST   = "Lab Test or Examination Name"
        LBCAT    = "Category for Lab Test"
        LBORRES  = "Result or Finding in Original Units"
        LBORRESU = "Original Units"
        LBSTRESC = "Character Result/Finding in Std Format"
        LBSTRESN = "Numeric Result/Finding in Standard Units"
        LBSTRESU = "Standard Units"
        LBNRIND  = "Reference Range Indicator"
        VISITNUM = "Visit Number"
        VISIT    = "Visit Name"
        LBDTC    = "Date/Time of Specimen Collection";
run;

/*** QC ***/
/* Check A: PROC CONTENTS */
proc contents data=sdtm.lb varnum; run;
proc contents data=sdtm2.lb varnum; run;
proc sql;
    select count(*) as Total_Records,
           count(distinct USUBJID) as Total_Subjects
    from sdtm.LB;
quit;
/* Validate LBSEQ uniqueness */
proc sql;
    select USUBJID,
           LBSEQ,
           count(*) as N
    from sdtm.LB
    group by USUBJID, LBSEQ
    having calculated N > 1;
quit;
/* Validate laboratory test consistency */
proc freq data=sdtm.LB;
    tables LBTESTCD*LBTEST / list missing;
run;
/* Validate reference range indicators */
proc freq data=sdtm.LB;
    tables LBTESTCD*LBNRIND / missing list;
run;
/* Validate missing laboratory results */
proc sql;
    select LBTESTCD,
           count(*) as Total,
           sum(missing(LBORRES)) as Missing_Results,
           sum(missing(LBSTRESN)) as Missing_Standard_Results
    from sdtm.LB
    group by LBTESTCD;
quit;
/* One additional validation: LOW and NORMAL */
/*  checking whether any results fall outside the expected distribution. */
proc sql;
    select LBTESTCD,
           min(LBSTRESN) as Minimum,
           max(LBSTRESN) as Maximum,
           mean(LBSTRESN) as Mean format=8.2,
           count(LBSTRESN) as Nonmissing
    from sdtm.LB
    group by LBTESTCD;
quit;
/* check date */
proc sql;
    select LBDTC,
           count(*) as Frequency
    from sdtm.LB
    group by LBDTC
    order by LBDTC;
quit;
data lb_date_check;
    set sdtm.LB;

    LBDATE = input(LBDTC, yymmdd10.);
    if missing(LBDATE) then Invalid_Date = 1;
    else Invalid_Date = 0;
    format LBDATE yymmdd10.;
run;
proc freq data=lb_date_check;
    tables Invalid_Date / missing;
run;

