/*===================================================================
 Program      : vs.sas
 Study        : STUDY01
 Purpose      : Create the SDTM Vital Signs (VS) domain
                from raw clinical trial data.
 Domain       : VS - Vital Signs
 Input        : RAW.RAW_VS
 Output       : SDTM.VS
 Standard     : Based on CDISC SDTMIG v3.4
 Method       : Standardize vital sign codes, results and units;
                derive study days and sequence numbers.
 Software     : SAS 9.4
 Author       : Jane Wu
 Created      : 2026-12-09
===================================================================*/

%include "/home/u64163495/Project/setup.sas";

proc contents data=raw.raw_vs varnum; run;
proc freq data=raw.raw_vs;
 tables VSTEST*VSTESTCD*VSORRESU VISIT*VISITNUM/list missing; 
run;

/* Step 1: Sort raw VS */
proc sort data=RAW.raw_VS out=raw_VS_s;
    by USUBJID VISITNUM VSTESTCD;
run;

/* Step 2: Create SDTM VS */
data SDTM.VS;
	retain STUDYID DOMAIN USUBJID VSSEQ VSTESTCD VSTEST VSCAT VSORRES
	VSORRESU VSSTRESC VSSTRESN VSSTRESU VSBLFL VISITNUM 
	VISIT VSDTC;
 	length USUBJID $40 DOMAIN $2 VSCAT $20 VSSTRESC $20 VSSTRESU $10 VSBLFL $1;
    set raw_VS_s;
    by USUBJID VISITNUM VSTESTCD;

    DOMAIN = "VS";
    VSCAT = "VITAL SIGNS";
    
    /* Assign sequence number within subject */
    if first.USUBJID then VSSEQ = 0;
    VSSEQ + 1;
    
    /* Standardize results */
    if not missing(VSORRES) then do;
        VSSTRESN = input(strip(VSORRES), ?? best32.);
        VSSTRESC = strip(put(VSSTRESN, best12.));
        VSSTRESU = VSORRESU;
    end;
    else do;
        call missing(VSSTRESC, VSSTRESN, VSSTRESU);
    end;

    /* Derive baseline flag */
    if VISITNUM = 10 and not missing(VSORRES) then VSBLFL = "Y";
	label
        STUDYID  = "Study Identifier"
        DOMAIN   = "Domain Abbreviation"
        USUBJID  = "Unique Subject Identifier"
        VSSEQ    = "Sequence Number"
        VSTESTCD = "Vital Sighs Test Short Name"
        VSTEST   = "Vital Sighs Test Name"
        VSCAT    = "Category for Vital Sighs Test"
        VSORRES  = "Result or Finding in Original Units"
        VSORRESU = "Original Units"
        VSSTRESC = "Character Result/Finding in Std Format"
        VSSTRESN = "Numeric Result/Finding in Standard Units"
        VSSTRESU = "Standard Units" 
        VSBLFL   = "Baseline record Flag"
        VISITNUM = "Visit Number"
        VISIT    = "Visit Name"
        VSDTC    = "Date/Time of Specimen Collection";
run;

/** Checking  **/
proc contents data=SDTM.vs varnum; run;
proc sql;
    select count(*) as Total_Records,
           count(distinct USUBJID) as Total_Subjects
    from SDTM.VS;
quit;
proc freq data=SDTM.VS;
    tables VSTESTCD*VSTEST VSBLFL/ missing LIST;
run;

/* validation: Baseline flag by test */
/* verify that each subject has exactly one baseline record for each test. */
proc freq data=SDTM.VS;
    where VSBLFL = "Y";
    tables VSTESTCD / missing;
run;

/* Validate standardized results and units */
proc freq data=SDTM.VS;
    tables VSTESTCD*VSORRESU*VSSTRESU / list missing;
run;
proc means data=SDTM.VS n nmiss min max mean maxdec=2;
    class VSTESTCD;
    var VSSTRESN;
run;

/* Check VSSEQ uniqueness within each subject */
proc sql;
    select USUBJID, VSSEQ, count(*) as N
    from SDTM.VS
    group by USUBJID, VSSEQ
    having calculated N > 1;
quit;
/* Check missing dates */
proc sql;
    select count(*) as Missing_VSDTC
    from SDTM.VS
    where missing(VSDTC);
quit;

/* Check ISO date validity */
data check_VS_date;
    set SDTM.VS;
    VSDT = input(VSDTC, yymmdd10.);
    if missing(VSDT) then Invalid_Date = 1;
    else Invalid_Date = 0;
    format VSDT yymmdd10.;
run;

proc freq data=check_VS_date;
    tables Invalid_Date / missing;
run;

/* Check missing original and standardized results */
proc sql;
    select
        count(*) as Total_Records,
        sum(missing(VSORRES)) as Missing_VSORRES,
        sum(missing(VSSTRESC)) as Missing_VSSTRESC,
        sum(missing(VSSTRESN)) as Missing_VSSTRESN,
        sum(missing(VSSTRESU)) as Missing_VSSTRESU
    from SDTM.VS;
quit;

proc sql;
    select count(*) as Duplicate_Count
    from (
        select usubjid, vsseq, count(*) as n
        from SDTM.VS
        group by usubjid, vsseq
        having calculated n > 1);
        
    select
        sum(missing(usubjid)) as Missing_USUBJID,
        sum(missing(vsseq)) as Missing_VSSEQ
    from SDTM.VS;
quit;



