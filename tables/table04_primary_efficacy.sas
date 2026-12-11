/*===================================================================
 Program      : table04_primary_efficacy.sas
 Study        : STUDY01
 Purpose      : Summarize Week 24 HbA1c and evaluate the primary
                efficacy endpoint using ANCOVA.
 Input        : ADAM.ADSL, ADAM.ADLB
 Output       : table04_primary_efficacy.pdf
 Reference    : STUDY01 Statistical Analysis Plan (SAP)
 Population   : Intent-to-Treat Population (Observed Cases)
 Method       : Calculate descriptive statistics and perform ANCOVA
                adjusting for baseline HbA1c; estimate LSMeans,
                treatment difference, 95% CI, and p-value.
 Software     : SAS 9.4
 Author       : Jane Wu
 Created      : 2026-12-09
===================================================================*/

%include "/home/u64163495/Project/setup.sas"; 

/* Step 1: get ITTFL-Intent-to-Treat Population Flag */
proc sort data=adam.adsl(keep=USUBJID ITTFL) out=adsl; by USUBJID; run;
proc sort data=adam.adlb out=adlb; by USUBJID; run;
data adlb;
    merge adlb(in=a) adsl;
    by USUBJID;
    if a;
run;
proc contents data=adlb varnum; run;

/* Select Week 24 HbA1c analysis records */
data efficacy;
    set adlb;

    where ITTFL = 'Y' and PARAMCD = 'HBA1C' and AVISITN = 60
      and TRT01A in ('Drug A', 'Placebo');

    /* Observed-case analysis */
    if nmiss(BASE, AVAL) = 0;
    keep USUBJID TRT01A BASE AVAL CHG;
run;

/* Verify analysis population */
proc freq data=efficacy;
    tables TRT01A / missing;
    title "Week 24 HbA1c Analysis Population";
run;
title;

/*Step 2 Obtain ITT population denominators */
proc sql noprint;
    select count(distinct USUBJID) into :n_druga trimmed
    from adam.adsl
    where ITTFL = 'Y' and TRT01A = 'Drug A';

    select count(distinct USUBJID) into :n_placebo trimmed
    from adam.adsl
    where ITTFL = 'Y' and TRT01A = 'Placebo';
    
    select count(distinct USUBJID) into :n_total trimmed
    from adam.adsl
    where ITTFL = 'Y' and TRT01A in ('Drug A', 'Placebo');
quit;
%put NOTE: Drug A ITT Population = &n_druga;
%put NOTE: Placebo ITT Population = &n_placebo;
%put NOTE: Total ITT Population = &n_total;

/* Step 3 — Generate descriptive statistics */
proc means data=efficacy noprint;
    class TRT01A;
    var BASE AVAL CHG;
    output out=desc_stats(drop=_FREQ_)
        n      = base_n    aval_n    chg_n
        mean   = base_mean aval_mean chg_mean
        std    = base_sd   aval_sd   chg_sd
        median = base_med  aval_med  chg_med
        min    = base_min  aval_min  chg_min
        max    = base_max  aval_max  chg_max;
run;

/* Review descriptive statistics */
proc print data=desc_stats noobs;
    title "Table 04 - Descriptive Statistics";
run;
title;

/* Step 4 — Perform ANCOVA and capture ODS results */
/* 4.1. Run ANCOVA and capture ODS output */
ods output LSMeans  = ancova_lsmeans Estimates = ancova_estimates
 OverallANOVA = ancova_anova;
proc glm data=efficacy order=internal;
    class TRT01A;
    model AVAL = TRT01A BASE;
    lsmeans TRT01A / stderr cl;
    estimate "Drug A vs. Placebo" TRT01A 1 -1;
    title "ANCOVA Analysis of Week 24 HbA1c";
run;
quit;
ods output close;
title;

/* Review ODS output datasets */
proc print data=ancova_lsmeans noobs;
    title "ANCOVA Adjusted LSMeans";
run;
proc print data=ancova_estimates noobs;
    title "ANCOVA Treatment Difference";
run;
proc print data=ancova_anova noobs;
    title "ANCOVA Overall ANOVA";
run;
title;
/* Step 4.3 — calculate the 95% confidence interval */
/*  Estimate: Adjusted treatment difference.
SE: Standard error of the treatment difference.
df: Residual degrees of freedom.
t: Critical value from the Student's t-distribution.*/

proc sql noprint; *retrieve the residual degrees of freedom.;
    select DF into :error_df trimmed
    from ancova_anova
    where upcase(strip(Source)) = 'ERROR';
quit;
%put NOTE: Residual Degrees of Freedom = &error_df;

/* calculate the confidence interval using SAS TINV() function */
data ancova_estimates_ci;
    set ancova_estimates;
    DF = &error_df;
    TCrit = tinv(0.975, DF);
    LowerCL = Estimate - TCrit * StdErr;
    UpperCL = Estimate + TCrit * StdErr;

    format Estimate StdErr TCrit LowerCL UpperCL 12.6;
run;
proc print data=ancova_estimates_ci noobs;
    title "ANCOVA Treatment Difference with 95% CI";
run;
title;

/* Step 5 — Convert descriptive statistics into reporting rows */
data desc_long;
    length Parameter $60 Treatment $10 Value $40;
    set desc_stats;

    /* Assign valid SAS column names */
    if _TYPE_ = 0 then Treatment = 'Total';
    else if TRT01A = 'Drug A' then Treatment = 'DrugA';
    else if TRT01A = 'Placebo' then Treatment = 'Placebo';

    /** Section 1: Baseline HbA1c **/
    Order = 2;
    Parameter = 'n';
    Value = strip(put(base_n, 8.));
    output;
    
    Order = 3;
    Parameter = 'Mean';
    Value = strip(put(base_mean, 8.2));
    output;
    
    Order = 4;
    Parameter = 'Standard Deviation';
    Value = strip(put(base_sd, 8.2));
    output;

    Order = 5;
    Parameter = 'Minimum, Maximum';
    Value = catx(', ', put(base_min, 8.2), put(base_max, 8.2));
    output;

    /** Section 2: Week 24 HbA1c **/
    Order = 7;
    Parameter = 'n';
    Value = strip(put(aval_n, 8.));
    output;

    Order = 8;
    Parameter = 'Mean';
    Value = strip(put(aval_mean, 8.2));
    output;
  
    Order = 9;
    Parameter = 'Standard Deviation';
    Value = strip(put(aval_sd, 8.2));
    output;
    
    Order = 10;
    Parameter = 'Minimum, Maximum';
    Value = catx(', ', put(aval_min, 8.2), put(aval_max, 8.2));
    output;

    /** Section 3: Change from Baseline**/
    Order = 12;
    Parameter = 'n';
    Value = strip(put(chg_n, 8.));
    output;
  
    Order = 13;
    Parameter = 'Mean';
    Value = strip(put(chg_mean, 8.2));
    output;
    
    Order = 14;
    Parameter = 'Standard Deviation';
    Value = strip(put(chg_sd, 8.2));
    output;
     
    keep Order Parameter Treatment Value;
run;

/* Step 6 — Prepare ANCOVA LSMean reporting rows */
data lsmeans_long;
    length Parameter $60 Treatment $10 Value $40;
    set ancova_lsmeans;

    if TRT01A = 'Drug A' then Treatment = 'DrugA';
    else if TRT01A = 'Placebo' then Treatment = 'Placebo';
    Order = 16;
    Parameter = 'ANCOVA-adjusted LSMean';
    Value = strip(put(LSMean, 10.4));
    keep Order Parameter Treatment Value;
run;
/* Step 7 — Prepare treatment difference, confidence interval and p-value */
data estimates_long;
    length Parameter $60 Treatment $10 Value $40;
    set ancova_estimates_ci;

    /* Display treatment comparison under Drug A */
    Treatment = 'DrugA';

    /* Adjusted treatment difference */
    Order = 17;
    Parameter = 'Adjusted Difference (Drug A - Placebo)';
    Value = strip(put(Estimate, 10.4));
    output;

    /* 95% confidence interval */
    Order = 18;
    Parameter = '95% Confidence Interval';
    Value = '(' || strip(put(LowerCL, 10.4)) || ', ' ||strip(put(UpperCL, 10.4)) ||')';
    output;

    /* P-value */
    Order = 19;
    Parameter = 'P-value';
    if missing(Probt) then Value = '';
    else if Probt < 0.0001 then Value = '< 0.0001';
    else Value = strip(put(Probt, 8.4));
    output;
    keep Order Parameter Treatment Value;
run;
proc contents data=ancova_lsmeans varnum; run;
proc contents data=ancova_estimates varnum; run;

/* Step 8 — Combine and transpose statistical results */
/* Combine all statistical results */
data table04_long;
    set desc_long lsmeans_long estimates_long;
run;

proc sort data=table04_long; by Order Parameter; run;
/* Convert treatment groups into columns */
proc transpose data=table04_long out=table04_stats(drop=_NAME_);
    by Order Parameter;
    id Treatment;
    var Value;
run;
/* Step 9 — Add section headings */
data table04_headers;
    length Parameter $60 DrugA Placebo Total $40;
    
    Order = 1;
    Parameter = 'Baseline HbA1c (%)';
    output;
    Order = 6;
    Parameter = 'Week 24 HbA1c (%)';
    output;
    Order = 11;
    Parameter = 'Change from Baseline (percentage points)';
    output;
    Order = 15;
    Parameter = 'ANCOVA Analysis of Week 24 HbA1c';
    output;
run;

/* Create final reporting dataset */
data table04;
    length Parameter $60 DrugA Placebo Total $40;
    set table04_headers table04_stats;
run;
proc sort data=table04; by Order; run;

/* Review final reporting dataset */
proc print data=table04 noobs;
    title "Table 04 - Final Reporting Dataset";
run;
title;

/** Step 10 — Generate publication-style Table 05 **/
*"Source: ADAM.ADSL and ADAM.ADLB. Synthetic clinical trial data.";
options orientation=landscape nodate nonumber topmargin=0.5in
 bottommargin=0.5in leftmargin=0.5in rightmargin=0.5in;
ods listing close;
ods pdf file="&outdir./Table04_Primary_Efficacy.pdf" style=journal; 
title1 j=c "Study STUDY01";
title2 j=c "Table 4. Primary Efficacy Endpoint";
title3 j=c "Change in HbA1c from Baseline to Week 24";
title4 j=c "Intent-to-Treat Population";
proc report data=table04 nowd headline headskip split='~'
    style(report)=[rules=groups frame=hsides cellpadding=5 cellspacing=0
         font_face="Arial" font_size=9pt]
    style(header)=[font_face="Arial" font_size=9pt font_weight=bold just=center
        borderbottomwidth=1 background=lightgray vjust=middle]
    style(column)=[font_face="Arial" font_size=9pt vjust=middle];
    
    column Order Parameter DrugA Placebo Total;
    define Order / order order=internal noprint;
    define Parameter / display "Parameter"
        style(column)=[just=left cellwidth=3.0in];
    define DrugA / display "Drug A~(N=&n_druga)"
        style(column)=[just=center cellwidth=1.5in];
    define Placebo / display "Placebo~(N=&n_placebo)"
        style(column)=[just=center cellwidth=1.5in];
     define Total / display "Total~(N=&n_total)"
        style(column)=[just=center cellwidth=1.5in];

    /* Apply section and row formatting */
    compute Parameter;
		if Order in (1, 6, 11, 15) then
            call define(_row_, "style", "style=[font_weight=bold background=cxE6EDF7]");
        else if Order in (17, 18, 19) then 
        	call define(_row_, "style", "style=[font_weight=bold]");
        else
            call define(_col_, "style", "style=[leftmargin=0.15in]");
    endcomp;
    compute before;
      line ' ';
    endcomp;
        /* footnotes */
    compute after / style=[just=left font_size=8pt font_face="Arial"
        font_weight=medium foreground=black background=white];
        line "  ";
        line "N = ITT population; n = subjects with nonmissing analysis values.";
        line "Treatment difference = Drug A minus Placebo.";
        line "Analysis is based on observed Week 24 data without imputation.";
    endcomp;
run;
title;
ods pdf close;
ods listing;

/* Check duplicate analysis records */
proc sql;
    select count(*) as Duplicate_Subjects
    from (select USUBJID from efficacy
        group by USUBJID
        having count(*) > 1
    ) as duplicates;
quit;
/* Check missing analysis values */
proc means data=efficacy n nmiss;
    class TRT01A;
    var BASE AVAL CHG;
run;
/* Check final table structure */
proc sql;
    select count(*) as Total_Rows, count(distinct Order) as Unique_Rows
    from table05;
quit;

