/*===================================================================
 Program      : figure04_sysbp_over_time.sas
 Study        : STUDY01
 Purpose      : Plot mean change from baseline in systolic blood
                pressure over time by treatment group.
 Input        : ADAM.ADVS
 Output       : figure04_sysbp_over_time.png
 Reference    : Statistical Analysis Plan (SAP)
 Population   : Safety Population
 Method       : Calculate mean change and standard error by treatment
                and visit; generate a line plot with error bars.
 Software     : SAS 9.4
 Author       : Jane Wu
 Created      : 2026-12-09
===================================================================*/

%include "/home/u64163495/Project/setup.sas";

/* Step 1 — Create the Figure 4 analysis dataset */
data fig4_input;
    set adam.advs;
    where PARAMCD = 'SYSBP' and SAFFL = 'Y' and ANL01FL = 'Y';

    /* Assign zero change at baseline for plotting */
    if ABLFL = 'Y' then PLOT_CHG = 0; else PLOT_CHG = CHG;
    
    label PLOT_CHG = "Change from Baseline in SYSBP (mmHg)";
    keep STUDYID USUBJID TRT01A PARAMCD AVISIT AVISITN
         ABLFL AVAL BASE CHG PLOT_CHG;
run;
/* Validate the input dataset */
proc sql;
    select count(*) as Total_Records,
           count(distinct USUBJID) as Total_Subjects,
           sum(ABLFL = 'Y') as Baseline_Records,
           sum(AVISITN > 10) as Postbaseline_Records,
           sum(missing(PLOT_CHG)) as Missing_Plot_CHG,
           sum(ABLFL = 'Y' and PLOT_CHG ne 0) as Invalid_Baseline
    from fig4_input;
quit;

/* Step 2 — calculate summary statistics */
*Use PROC MEANS to calculate the observed sample size, mean, standard 
deviation and standard error by treatment and visit;
proc means data=fig4_input nway noprint;
    class TRT01A AVISITN AVISIT;
    var PLOT_CHG;
    output out=fig4_stats(drop=_TYPE_ _FREQ_)
        n=N mean=MEAN_CHG std= SD_CHG stderr = SE_CHG;
run;
/* Calculate error bar limits */
data fig4_summary;
    set fig4_stats;
    LOWER_SE = MEAN_CHG - SE_CHG;
    UPPER_SE = MEAN_CHG + SE_CHG;
    label
        N        = "Observed Sample Size"
        MEAN_CHG = "Mean Change from Baseline"
        SD_CHG   = "Standard Deviation"
        SE_CHG   = "Standard Error"
        LOWER_SE = "Mean Minus Standard Error"
        UPPER_SE = "Mean Plus Standard Error";
    format MEAN_CHG SD_CHG SE_CHG LOWER_SE UPPER_SE 8.3;
run;
proc sort data=fig4_summary; by TRT01A AVISITN; run;

title "Figure 4 Summary Statistics";
proc print data=fig4_summary noobs;
    var TRT01A AVISITN AVISIT N MEAN_CHG SD_CHG SE_CHG LOWER_SE UPPER_SE;
run;
title;

/* Step 3 — derive treatment labels */
proc sql;
    create table fig4_denoms as
    select TRT01A, count(distinct USUBJID) as BigN
    from adam.adsl
    where SAFFL = 'Y'
    group by TRT01A;
quit;

proc sql;
    create table fig4_plot as
    select a.*, b.BigN
    from fig4_summary as a
    left join fig4_denoms as b on a.TRT01A = b.TRT01A
    order by a.TRT01A, a.AVISITN;
quit;

data fig4_plot;
    set fig4_plot;
    length TRT_Label $50;
    TRT_Label = cats(strip(TRT01A), ' (N=', strip(put(BigN, best.)),')' );

    /* CATS removes surrounding spaces. CATX preserves the desired separation. */
    TRT_Label = catx(' ', TRT01A, cats('(N=', put(BigN, best. -l), ')') );
run;

/* Step 4 — Create treatment attributes */
*use a discrete attribute map to control the treatment colors, line patterns 
and marker symbols;
data fig4_attrmap;
    length ID $8 Value $50 LineColor $12 MarkerColor $12
           MarkerSymbol $20 LinePattern $12;
    ID = 'TRT';
    Value        = 'Drug A';
    LineColor    = 'CX4472C4';
    MarkerColor  = 'CX4472C4';
    MarkerSymbol = 'CircleFilled';
    LinePattern  = 'Solid';
    output;

    Value        = 'Placebo';
    LineColor    = 'CXED7D31';
    MarkerColor  = 'CXED7D31';
    MarkerSymbol = 'SquareFilled';
    LinePattern  = 'Solid';
    output;
run;
proc sql;
    create table fig4_attrmap_final as
    select a.ID,
           catx(' ', a.Value, cats('(N=', put(b.BigN,best. -l), ')')
           ) as Value length=50,
           a.LineColor, a.MarkerColor, a.MarkerSymbol,
           a.LinePattern
    from fig4_attrmap as a
    inner join work.fig4_denoms as b on a.Value = b.TRT01A;
quit;

/* Step 5 — Generate Figure 8 using PROC SGPLOT */
data fig4_final;
    set fig4_plot;
    if TRT01A = 'Drug A' then do;
        DrugA_Mean  = MEAN_CHG;
        DrugA_Lower = LOWER_SE;
        DrugA_Upper = UPPER_SE;
    end;
    else if TRT01A = 'Placebo' then do;
        Placebo_Mean  = MEAN_CHG;
        Placebo_Lower = LOWER_SE;
        Placebo_Upper = UPPER_SE;
    end;
    format AVISITN visitfmt.;
run;

/* Step 5 — Generate Figure 8  */
ods listing gpath="&root./output" image_dpi=300;;
ods graphics on / reset=all width=8in height=5in
    imagename="figure04_sysbp_over_time" imagefmt=png;
    
title1 h=12pt "Figure 4. Mean Change from Baseline in Systolic Blood Pressure";
title2 h=11pt "By Visit and Treatment Group";
title3 h=10pt "Safety Population";

footnote1 j=l h=8pt color=black
    "Error bars represent +/- 1 standard error of the mean.";
footnote2 j=l h=8pt color=black
    "Observed data are summarized without imputation.";
footnote3 j=l h=8pt color=black
    "Baseline change is set to zero for graphical presentation.";
proc sgplot data=fig4_plot dattrmap=fig4_attrmap_final noborder;
    /* Zero-change reference line */
    refline 0 / axis=y lineattrs=( color=gray pattern=shortdash thickness=1);
    
    /* Mean change over time */
    series x=AVISITN y=MEAN_CHG / group=TRT_Label attrid=TRT
        lineattrs=(thickness=2) name='trend';
        
    /* Markers and standard error bars */
    scatter x=AVISITN y=MEAN_CHG / group=TRT_Label attrid=TRT
        yerrorlower=LOWER_SE yerrorupper=UPPER_SE
        markerattrs=(size=8) errorbarattrs=(thickness=1.5);
        
    /* X-axis */
    xaxis type=discrete discreteorder=unformatted
        label="Analysis Visit" labelattrs=(size=11pt)
        valueattrs=(size=10pt) offsetmin=0.07 offsetmax=0.07;
        
    /* Y-axis */
    yaxis label="Mean Change from Baseline (mmHg)"
        labelattrs=(size=11pt) valueattrs=(size=10pt) grid;
        
    /* Treatment legend */
    keylegend 'trend' /location=outside position=bottom
        across=2 title="Treatment Group" valueattrs=(size=10pt);
    format AVISITN visitfmt.;
run;
title;
footnote;


