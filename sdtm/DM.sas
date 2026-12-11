/*===================================================================
 Program      : dm.sas
 Study        : STUDY01
 Purpose      : Create the SDTM Demographics (DM) domain
                from raw clinical trial data.
 Domain       : DM - Demographics
 Input        : RAW.RAW_DM
 Output       : SDTM.DM
 Standard     : Based on CDISC SDTMIG v3.4
 Method       : Map demographic variables, standardize terminology,
                and derive subject identifiers and reference dates.
 Software     : SAS 9.4
 Author       : Jane Wu
 Created      : 2026-12-09
===================================================================*/

%include "/home/u64163495/Project/setup.sas";

/* Step 1: Create DM domain */
data sdtm.dm;
     retain STUDYID DOMAIN USUBJID SUBJID SITEID  AGE AGEU SEX RACE ARMCD 
	ARM ACTARMCD ACTARM RFICDTC COUNTRY;
    length USUBJID $40 DOMAIN $2 AGEU $10 SEX $1 RACE $40
           ARMCD $20 ARM $200 ACTARMCD $20 ACTARM $200 COUNTRY $3;
         
    set raw.raw_dm(rename=(RACE=RACE_RAW ARM=ARM_RAW ACTARM=ACTARM_raw
    USUBJID=USUBJID_raw));
    
    DOMAIN  = "DM";
    /* Subject identifiers */
    USUBJID = catx("-", STUDYID, strip(SUBJID));

    /* Informed consent date */
/*     RFICDTC = strip(RFICDTC); */

    /* Age and age units */
    AGEU = "YEARS";
    /* Sex */
    SEX = upcase(strip(SEX));
    /* Race: Map to CDISC terminology */
    select (upcase(strip(RACE_RAW)));
        when ("WHITE") RACE = "WHITE";
        when ("BLACK") RACE = "BLACK OR AFRICAN AMERICAN";
        when ("ASIAN") RACE = "ASIAN";
        when ("OTHER") RACE = "OTHER";
        otherwise RACE = strip(RACE_RAW);
    end;
    /* Planned treatment */
    select (upcase(strip(ARM_RAW)));
        when ("DRUG A") do;
            ARMCD = "DRUGA";
            ARM = "Drug A";
        end;
        when ("PLACEB") do;
            ARMCD = "PLACEBO";
            ARM = "Placebo";
        end;
        otherwise ARMCD = "";
    end;

    /* Actual treatment */
    select (upcase(strip(ACTARM_raw)));
        when ("DRUG A") do;
            ACTARMCD = "DRUGA";
            ACTARM = "Drug A";
        end;
        when ("PLACEB") do;
            ACTARMCD = "PLACEBO";
            ACTARM = "Placebo";
        end;
        otherwise ACTARMCD = "";
    end;

    /* Country */
    COUNTRY = "USA";
    /* RFSTDTC and RFENDTC will be derived from EX later */
    keep STUDYID DOMAIN USUBJID SUBJID SITEID  AGE AGEU SEX RACE ARMCD 
	ARM ACTARMCD ACTARM RFICDTC COUNTRY;
label
    STUDYID  = "Study Identifier"
    DOMAIN   = "Domain Abbreviation"
    USUBJID  = "Unique Subject Identifier"
    SUBJID   = "Subject Identifier for the Study"
    SITEID   = "Study Site Identifier"
    RFICDTC  = "Date/Time of Informed Consent"
    AGE      = "Age"
    AGEU     = "Age Units"
    SEX      = "Sex"
    RACE     = "Race"
    ARMCD    = "Planned Arm Code"
    ARM      = "Description of Planned Arm"
    ACTARMCD = "Actual Arm Code"
    ACTARM   = "Description of Actual Arm"
    COUNTRY  = "Country";
run;

*** QC ***;
PROC CONTENTS data=sdtm.dm varnum; run;
proc print data=sdtm.dm(obs=10);
    var STUDYID SUBJID USUBJID SITEID;
run;
PROC FREQ data=sdtm.dm;
tables ARM*ACTARM RFICDTC ARM*ARMCD ACTARM*ACTARMCD SEX RACE COUNTRY/missing list;
run;
*check subject count;
proc sql;
    select
        count(*) as Total_Records,
        count(distinct USUBJID) as Unique_USUBJID,
        count(distinct SUBJID) as Unique_SUBJID
    from sdtm.dm;
quit;

proc sql;
    select *
    from sdtm.dm
    where USUBJID ne catx("-", STUDYID, SUBJID);
quit;










