/*===================================================================
 Program      : ae.sas
 Study        : STUDY01
 Purpose      : Create the SDTM Adverse Events (AE) domain
                from raw adverse event data.
 Domain       : AE - Adverse Events
 Input        : RAW.RAW_AE
 Output       : SDTM.AE
 Standard     : Based on CDISC SDTMIG v3.4
 Method       : Map adverse event variables, standardize terminology,
                and derive event study days.
 Software     : SAS 9.4
 Author       : Jane Wu
 Created      : 2026-12-09
===================================================================*/

%include "/home/u64163495/Project/setup.sas";

/* Step 1: Sort raw AE records */
proc sort data=raw.raw_AE out=raw_AE_sorted;
    by USUBJID AESTDTC AETERM;
run;
/* Step 2: Create SDTM AE */
data AE;
	retain STUDYID DOMAIN USUBJID AESEQ AETERM AEDECOD AESEV 
	AESER AEOUT AEACN AESTDTC AEENDTC;
    length
        STUDYID  $7
        DOMAIN   $2
        USUBJID  $40
        AETERM   $30
        AEDECOD  $30
        AESEV    $8
        AESER    $1
        AEOUT    $40
        AEACN    $20
        AESTDTC  $10
        AEENDTC  $10;

    set raw_AE_sorted;
    by USUBJID AESTDTC AETERM;

    DOMAIN = "AE";
    
    /* Assign AESEQ within each subject */
    if first.USUBJID then AESEQ = 0;
    AESEQ + 1;
    
    /* AEOUT controlled terminology */
    if upcase(strip(AEOUT)) = "RECOVERED" then
        AEOUT = "RECOVERED/RESOLVED";
    else if upcase(strip(AEOUT)) = "NOT RECOVERED" then
        AEOUT = "NOT RECOVERED/NOT RESOLVED";
        
    keep STUDYID DOMAIN USUBJID AESEQ AETERM AEDECOD AESEV AESER AEOUT 
	AEACN AESTDTC AEENDTC;
run;

/* Merge DM and derive AESTDY / AEENDY */
/* Step 1: Sort AE and DM */
proc sort data=AE; by STUDYID USUBJID; run;
proc sort data=sdtm.DM(keep=STUDYID USUBJID RFSTDTC) out=dm; 
by STUDYID USUBJID; 
run;

/* Step 2: Merge DM reference date with AE */
data AE;
    merge AE(in=a) DM;
    by STUDYID USUBJID;
    if a;

    /* Convert ISO 8601 character dates to SAS dates */
    if not missing(AESTDTC) and not missing(RFSTDTC) then do;
        AE_START = input(AESTDTC, yymmdd10.);
        RF_START = input(RFSTDTC, yymmdd10.);
        /* Derive AESTDY */
        if AE_START >= RF_START then AESTDY = AE_START - RF_START + 1;
        else AESTDY = AE_START - RF_START;
    end;

    /* Derive AEENDY */
    if not missing(AEENDTC) and not missing(RFSTDTC) then do;
        AE_END = input(AEENDTC, yymmdd10.);
        if AE_END >= RF_START then AEENDY = AE_END - RF_START + 1;
        else AEENDY = AE_END - RF_START;
    end;
    drop AE_START AE_END RF_START RFSTDTC;
run;

/* Add AEBODSYS */
data AE;
	retain STUDYID DOMAIN USUBJID AESEQ AETERM AEDECOD AEBODSYS
        AESEV AESER AEOUT AEACN AESTDTC AESTDY AEENDTC AEENDY;
    length AEBODSYS $40;
    set AE;
    select (upcase(strip(AEDECOD)));
        when ("DIARRHEA", "NAUSEA")
            AEBODSYS = "GASTROINTESTINAL DISORDERS";
        when ("DIZZINESS", "HEADACHE")
            AEBODSYS = "NERVOUS SYSTEM DISORDERS";
        when ("HYPOGLYCEMIA")
            AEBODSYS = "METABOLISM AND NUTRITION DISORDERS";
        otherwise AEBODSYS = "";
    end;
    label
        STUDYID  = "Study Identifier"
        DOMAIN   = "Domain Abbreviation"
        USUBJID  = "Unique Subject Identifier"
        AESEQ    = "Sequence Number"
        AETERM  = "Reported Term for the Adverse Event"
        AEDECOD = "Dictionary-Derived Term"
        AEBODSYS = "Body System or Organ Class"
        AESEV = "Severity of Adverse Event"
        AESER = "Serious Event"
        AEOUT = "Outcome of Adverse Event"       
        AEACN = "Action Taken with Study Treatment."
        AESTDY = 'Study Day of Start of Treatment'
        AEENDY = 'Study Day of End of Treatment'
        AESTDTC  = 'Start Date/Time of Treatment'
        AEENDTC  = 'End Date/Time of Treatment';
run;
proc sort data=AE out=sdtm.ae;
    by USUBJID AESTDTC AETERM;
run;

*** QC **;
/* Check A: PROC CONTENTS */
proc contents data=sdtm.AE varnum; run;
/* Check B: Study-day descriptive statistics */
proc means data=AE n nmiss min max;
    var AESTDY AEENDY;
run;
/* Check C: Verify date and study-day consistency */
proc print data=AE(obs=10);
    var USUBJID AESTDTC AESTDY AEENDTC AEENDY;
run;
/* Check D: Verify the 12 missing end dates */
data AE_CHECK;
    set AE;
    length ENDTC_STATUS $10;
    if missing(AEENDTC) then ENDTC_STATUS = "MISSING";
    else ENDTC_STATUS = "AVAILABLE";
run;
proc freq data=AE_CHECK;
    tables AEOUT*ENDTC_STATUS/ missing list;
run;

/* check AEBODSYS */
proc freq data=AE;
    tables AEDECOD*AEBODSYS / missing list;
run;
proc sql;
    select
        count(*) as TOTAL,
        sum(missing(AEBODSYS)) as MISSING_AEBODSYS
    from AE;
quit;
