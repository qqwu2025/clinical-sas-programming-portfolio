/*===================================================================
 Program      : listing02_sae.sas
 Study        : STUDY01
 Purpose      : List serious adverse events by subject.
 Input        : ADAM.ADAE
 Output       : listing02_sae.pdf
 Reference    : STUDY01 Statistical Analysis Plan (SAP)
 Population   : Safety Population
 Method       : Select serious adverse events and generate
                a subject-level listing using PROC REPORT.
 Software     : SAS 9.4
 Author       : Jane Wu
 Created      : 2026-12-09
===================================================================*/

%include "/home/u64163495/Project/setup.sas";

data adae_listing3;
    set adam.adae;
    where SAFFL='Y' and AESER='Y';
    format ASTDT AENDT DATE9.;
run;
/* Sort SAE records */
proc sort data=adae_listing3;
    by TRT01A USUBJID AEBODSYS AEDECOD ASTDT AESEQ;
run;
/* Step 2. Validate SAE records */
/* SAE records by treatment */
proc sql;
    select TRT01A, count(*) as Total_SAE_Records,
           count(distinct USUBJID) as Total_Subjects
    from adae_listing3
    group by TRT01A;
quit;
/* SAE characteristics */
proc freq data=adae_listing3;
    tables AESEV AEOUT AEACN TRTEMFL / missing;
run;
/* Review all SAE records */
proc print data=adae_listing3 noobs;
    var TRT01A USUBJID AEBODSYS AEDECOD ASTDT AENDT AESEV
        AESER AEACN AEOUT TRTEMFL;
run;

/* Step 3. Generate the SAE listing */
options orientation=landscape papersize=A4 nodate nonumber topmargin=0.5in
        bottommargin=0.5in leftmargin=0.4in rightmargin=0.4in;
ods escapechar='^';
ods pdf file="&outdir./listing02_sae.pdf" style=journal;
title1 j=c font="Arial" height=10pt "Study STUDY01";
title2 j=c font="Arial" height=10pt "Listing 2. Serious Adverse Events";
title3 j=c font="Arial" height=10pt "Safety Population";
footnote1 j=l font="Arial" height=8pt
    "Note: All serious adverse events in the Safety Population are included.";
footnote2 j=l font="Arial" height=8pt
    "TEAE = Treatment-Emergent Adverse Event; Y = Yes; N = No.";
footnote3 j=l font="Arial" height=8pt
    "Source: ADAE";
proc report data=adae_listing3 nowd split='|'
    style(report)=[frame=hsides rules=groups cellpadding=3pt cellspacing=0
        background=white bordercolor=black borderwidth=0.5pt outputwidth=100%]
    style(header)=[font_face="Arial" font_size=8pt font_weight=bold
        foreground=black background=white just=center]
    style(column)=[font_face="Arial" font_size=8pt foreground=black
        background=white vjust=top];

    columns TRT01A USUBJID AEBODSYS AEDECOD
            ASTDT AENDT AESEV AESER AEACN AEOUT TRTEMFL;
    define TRT01A / order left "Treatment" style(column)=[cellwidth=0.60in];
    define USUBJID / display center "Subject ID" style(column)=[cellwidth=0.85in];
    define AEBODSYS / display left "System Organ Class" style(column)=[cellwidth=1.20in];
    define AEDECOD / display left "Preferred Term" style(column)=[cellwidth=0.90in];
    define ASTDT / display center "Start Date" format=date9. style(column)=[cellwidth=0.75in];
    define AENDT / display center "End Date" format=date9. style(column)=[cellwidth=0.75in];
    define AESEV / display center "Severity" style(column)=[cellwidth=0.65in];
    define AESER / display center "Serious" style(column)=[cellwidth=0.45in];
    define AEACN / display left "Action Taken" style(column)=[cellwidth=1.00in];
    define AEOUT / display left "Outcome" style(column)=[cellwidth=1.30in];
    define TRTEMFL / display center "TEAE Flag" style(column)=[cellwidth=0.65in];
run;
ods pdf close;
title;
footnote;