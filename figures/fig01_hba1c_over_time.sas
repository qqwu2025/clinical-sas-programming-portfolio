/*===================================================================
 Program      : figure01_hba1c_over_time.sas
 Study        : STUDY01
 Purpose      : Plot mean change from baseline in HbA1c
                over time by treatment group.
 Input        : ADAM.ADSL, ADAM.ADLB
 Output       : figure01_hba1c_over_time.png
 Reference    : Statistical Analysis Plan (SAP)
 Population   : Intent-to-Treat Population
 Method       : Calculate mean change and standard error by treatment
                and visit; generate a line plot with error bars.
 Software     : SAS 9.4
 Author       : Jane Wu
 Created      : 2026-12-09
===================================================================*/

%include "/home/u64163495/Project/setup.sas";


/* Step 0: Obtain ITT Population Flag from ADSL */
proc sort data=adam.adsl(keep=USUBJID ITTFL) out=adsl;
    by USUBJID;
run;
proc sort data=adam.adlb out=adlb;
    by USUBJID;
run;
data adlb;
    merge adlb(in=a) adsl(in=b);
    by USUBJID;
    if a and b;
run;
/* checking */
proc freq data=adlb;
    tables ITTFL / missing list;
run;

/* Step 1: Summarize HbA1c Change from Baseline */
proc means data=adlb nway noprint;
    where PARAMCD = "HBA1C" and ITTFL = "Y"
      and ANL01FL = "Y" and not missing(CHG);
    class TRT01A AVISITN AVISIT;
    var CHG;
    
    output out=eff_summary(drop=_TYPE_ _FREQ_)
        n=N
        mean=MEAN_CHG
        std=SD_CHG
        stderr=SE_CHG;
run;

/* Step 2: Calculate Standard Error Limits */
data eff_plot;
    set eff_summary;
    if N > 0;

    LOWER = MEAN_CHG - SE_CHG;
    UPPER = MEAN_CHG + SE_CHG;

    label MEAN_CHG = "Mean Change from Baseline"
          SE_CHG   = "Standard Error"
          LOWER    = "Lower SE Limit"
          UPPER    = "Upper SE Limit";
run;
proc sort data=eff_plot;
    by AVISITN TRT01A;
run;

/* Step 3: Review Summary Statistics */
proc print data=eff_plot noobs;
    var TRT01A AVISITN AVISIT N
        MEAN_CHG SD_CHG SE_CHG LOWER UPPER;
    format MEAN_CHG SD_CHG SE_CHG LOWER UPPER 8.3;
run;

/* Step 4: Generate Figure 1 */
ods listing gpath="&root./output" image_dpi=300;
ods graphics / reset width=9in height=5.5in
    imagename="figure01_hba1c_over_time" imagefmt=png;    
title1 j=c font="Arial" height=10pt "Figure 1. Mean Change from Baseline in HbA1c Over Time";
title2 j=c font="Arial" height=10pt "Intent-to-Treat Population";
footnote1 j=l font="Arial" height=8pt
    "Data are presented as mean change from baseline +/- standard error (SE).";
footnote2 j=l font="Arial" height=8pt
    "Analysis is based on observed data without imputation of missing values.";
proc sgplot data=eff_plot;
    /* Treatment Colors and Line Patterns */
    styleattrs datacontrastcolors=(CX2166AC CXB2182B)
        datalinepatterns=(solid shortdash)
        datasymbols=(circlefilled squarefilled);

    /* Reference Line at Zero */
    *refline 0 / axis=y lineattrs=(color=gray pattern=shortdash thickness=1.2);
	refline 0 / axis=y lineattrs=(pattern=shortdash color=gray thickness=1.2) 
		label='No change from baseline';
		
    /* Mean Change Over Time */
    series x=AVISIT y=MEAN_CHG / group=TRT01A markers name="trt"
        lineattrs=(thickness=2) markerattrs=(size=5);

    /* Standard Error Bars */
     highlow x=AVISIT low=LOWER high=UPPER / group=TRT01A
        type=bar barwidth=0.15; 

    xaxis label="Study Visit" discreteorder=data;
    yaxis label="Mean Change from Baseline in HbA1c (%)" grid;
    keylegend "trt" / title="Treatment" location=outside position=bottom 
    across=2;
run;
title;
footnote;
ods graphics / reset;