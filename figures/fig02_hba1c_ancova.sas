/*===================================================================
 Program      : figure02_hba1c_ancova.sas
 Study        : STUDY01
 Purpose      : Display the ANCOVA-adjusted treatment difference
                in HbA1c at Week 24.
 Input        : ADAM.ADSL, ADAM.ADLB
 Output       : figure02_hba1c_ancova.png
 Reference    : Statistical Analysis Plan (SAP)
 Population   : Intent-to-Treat Population (Observed Cases)
 Method       : Perform baseline-adjusted ANCOVA and display the
                treatment difference with its 95% confidence interval.
 Software     : SAS 9.4
 Author       : Jane Wu
 Created      : 2026-12-09
===================================================================*/

%include "/home/u64163495/Project/setup.sas";

/* Step 1: Prepare Week 24 primary efficacy data */
data ancova_input;
    set adam.adlb;
    where PARAMCD = 'HBA1C' and AVISIT = 'Week 24'
          and ANL01FL = 'Y' and TRT01A in ('Drug A', 'Placebo')
          and not missing(AVAL) and not missing(BASE);
    keep STUDYID USUBJID TRT01A PARAMCD AVISIT AVAL BASE CHG;
run;
/* Validate the analysis population */
proc means data=ancova_input n mean std min max maxdec=3;
    class TRT01A;
    var BASE AVAL CHG;
run;

/* Step 2: ANCOVA and ODS output extraction */
ods trace on;
ods output LSMeans = glm_lsmeans Estimates = glm_estimate
     	   ModelANOVA = glm_anova OverallANOVA = work.glm_overall;
proc glm data=ancova_input order=internal;
    class TRT01A;
    model AVAL = TRT01A BASE / solution;
    lsmeans TRT01A / stderr cl;
    estimate 'Drug A vs. Placebo' TRT01A 1 -1;
run;
quit;
ods output close;
ods trace off;

/* Examine the ODS output datasets */
title "ANCOVA Least Squares Means";
proc print data=work.glm_lsmeans noobs; run;
title "ANCOVA Treatment Difference";
proc print data=work.glm_estimate noobs; run;
title "ANCOVA Overall ANOVA";
proc print data=work.glm_overall noobs; run;
title "Structure of GLM_ESTIMATE";
proc contents data=work.glm_estimate varnum; run;
title "Structure of GLM_OVERALL";
proc contents data=work.glm_overall varnum; run;

/* Step 3 — Extract residual degrees of freedom from GLM_OVERALL*/
data glm_error_df;
    set glm_overall;
    where Source = 'Error' and Dependent = 'AVAL';
    keep Dependent DF;
run;
proc print data=glm_error_df noobs;
run;

/* Step 4 — Combine the ANCOVA results */
*use PROC SQL to join the treatment estimate with the residual degrees of freedom;
proc sql;
    create table fig2_stats as
    select a.Dependent, a.Parameter, a.Estimate, a.StdErr, a.tValue,  
    	   a.Probt as PValue, b.DF
    from glm_estimate as a
    inner join glm_error_df as b on a.Dependent = b.Dependent
    where a.Parameter = 'Drug A vs. Placebo' and a.Dependent = 'AVAL';
quit;
proc print data=fig2_stats noobs; run;

/*Step 5 — Dynamically derive statistical results for Figure 4 */
data fig2_ancova;
    length Comparison $40 CI_Text $80 P_Text $30;
    set fig2_stats;
    Comparison = Parameter;
    /* Confidence level */
    Alpha = 0.05;
    /* Calculate critical t-value */
    TCrit = tinv(1 - Alpha/2, DF);
    /* Calculate margin of error */
    Margin = TCrit * StdErr;
    /* Calculate 95% confidence limits */
    LCL95 = Estimate - Margin;
    UCL95 = Estimate + Margin;

    /* Vertical plotting position */
    Y = 1;

    /* Dynamically generate CI text */
    CI_Text = catx(' ', '95% CI:', cats('(', put(LCL95, 8.3), ','),
        cats(put(UCL95, 8.3), ')') );

    /* Dynamically generate p-value text */
    if missing(PValue) then P_Text = 'p = Missing';
    else if PValue < 0.0001 then P_Text = 'p < 0.0001';
    else P_Text = catx(' ', 'p =', put(PValue, 8.4));

    label
        Estimate = "Adjusted Treatment Difference"
        StdErr   = "Standard Error"
        DF       = "Residual Degrees of Freedom"
        TCrit    = "Critical t-value"
        Margin   = "Margin of Error"
        LCL95    = "Lower 95% Confidence Limit"
        UCL95    = "Upper 95% Confidence Limit"
        PValue   = "P-value";

    format Estimate LCL95 UCL95 8.3 StdErr TCrit Margin 12.8 PValue pvalue8.4;
    keep Comparison Estimate StdErr DF TCrit Margin LCL95 UCL95 PValue Y CI_Text P_Text;
run;
title "Dynamically Derived ANCOVA Results";
proc print data=fig2_ancova noobs; run;
title;

/* Validate the dynamically derived results */
proc sql;
    select count(*) as Total_Records,
		sum(case when nmiss(Estimate, StdErr, DF, LCL95, UCL95, PValue) > 0
        	then 1 else 0 end) as Missing_Results,
        sum(case when LCL95 > Estimate or UCL95 < Estimate
        	then 1 else 0 end) as Invalid_CI,
        sum(case when LCL95 > UCL95 then 1 else 0 end) as Invalid_CI_Order,
        sum(case when missing(StdErr) or StdErr <= 0 then 1 else 0 end) as Invalid_SE,
        sum(case when missing(DF) or DF <= 0 then 1 else 0 end) as Invalid_DF,
        sum(case when missing(PValue) or PValue < 0 or PValue > 1
            then 1 else 0 end) as Invalid_PValue,
        sum(case when abs((LCL95 + UCL95)/2 - Estimate) > 1E-8
            then 1 else 0  end) as CI_Not_Symmetric
    from fig2_ancova;
quit;
proc sql;
    create table qc_fig2_direction as
    select a.LSMean as DrugA_LSMean,
           b.LSMean as Placebo_LSMean,
           a.LSMean - b.LSMean as Expected_Difference,
           c.Estimate as Actual_Difference,
           abs(calculated Expected_Difference - c.Estimate) as Absolute_Difference,

           case
               when calculated Absolute_Difference < 1E-8 then 'PASS'
               else 'FAIL'
           end as QC_Status

    from glm_lsmeans as a, glm_lsmeans as b, fig2_ancova as c
    where a.TRT01A = 'Drug A' and b.TRT01A = 'Placebo'
          and a.Dependent = 'AVAL' and b.Dependent = 'AVAL';
quit;
proc print data=qc_fig2_direction noobs; run;

/*Step 6 — Generate dynamic macro variables */
%let fig2_ci=;
%let fig2_p=;
data _null_;
    set work.fig2_ancova;
    call symputx('fig2_ci', CI_Text, 'G');
    call symputx('fig2_p', P_Text, 'G');
run;
%put NOTE: FIG2_CI = &fig2_ci;
%put NOTE: FIG2_P  = &fig2_p;

/* Dynamically derive the axis boundaries */
data _null_;
    set fig2_ancova;
    /* Include both confidence limits and zero */
    Axis_Lower = min(LCL95, 0);
    Axis_Upper = max(UCL95, 0);

    /* Add padding to both sides */
    Axis_Range = Axis_Upper - Axis_Lower;
    Padding = max(Axis_Range * 0.10, 0.05);

    /* Round outward to the nearest 0.1 */
    XMin = floor((Axis_Lower - Padding)*10)/10;
    XMax = ceil((Axis_Upper + Padding)*10)/10;

    /* Create global macro variables */
    call symputx('fig2_xmin', XMin, 'G');
    call symputx('fig2_xmax', XMax, 'G');
run;
%put NOTE: FIG2_XMIN = &fig2_xmin;
%put NOTE: FIG2_XMAX = &fig2_xmax;

/* Step 7 — Generate the final Figure 4 */
ods listing gpath="&root./output" image_dpi=300;
ods graphics / reset width=8in height=4.5in
    imagename="figure02_hba1c_ancova" imagefmt=png;
title1 "Figure 2. ANCOVA-Adjusted Treatment Difference";
title2 "in HbA1c at Week 24";
title3 "Intent-to-Treat Population";
footnote1 j=l h=8pt "Treatment difference is calculated as Drug A minus Placebo.";
footnote2 j=l h=8pt "ANCOVA model includes treatment and baseline HbA1c.";
footnote3 j=l h=8pt "Negative values favor Drug A. Error bars represent 95% confidence intervals.";
proc sgplot data=work.fig2_ancova noautolegend;
	 /* Reference Line at Zero */
    refline 0 / axis=x lineattrs=(color=gray pattern=shortdash thickness=2);
    
    /* Adjusted Treatment Difference and 95% CI */
    scatter x=Estimate y=Y / xerrorlower=LCL95 xerrorupper=UCL95
        markerattrs=(symbol=squarefilled color=CX4472C4  size=12)
        errorbarattrs=(color=CX4472C4 thickness=2)
        datalabel=Estimate datalabelpos=top
        datalabelattrs=(size=11 weight=bold);
        
    xaxis label= "Adjusted Treatment Difference (Percentage Points)"
        min=&fig2_xmin max=&fig2_xmax grid gridattrs=(color=lightgray)
        labelattrs=(family="Arial" size=10)
        valueattrs=(family="Arial" size=9);
    yaxis min=0 max=2 display=none;
    
     /* Statistical Results */
    inset "&fig2_ci" "&fig2_p" / position=bottomleft textattrs=(size=10);
run;
title;
footnote;
ods graphics / reset;


