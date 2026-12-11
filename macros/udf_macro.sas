/*===================================================================
 Program      : udf_macro.sas
 Study        : STUDY01
 Purpose      : Define reusable SAS macros to standardize
                clinical reporting and reduce repetitive code
 Input        : Macro-specific input datasets and parameters
 Output       : Reusable SAS macro definitions
 Software     : SAS 9.4
 Author       : Jane Wu
 Created      : 2026-12-09
====================================================================*/

%macro prepare_teae_report(indata=, outdata=, rowtype=, display=);
    data &outdata.;
        set &indata.;
        length RowType $3 Display $100 TrtVar $20 Result $20;

        /* Assign row type and display label */
        RowType = "&rowtype.";
        Display = &display.;

        /* Assign treatment column identifier */
        select (TRT01A);
            when ('Drug A')  TrtVar='Drug_A';
            when ('Placebo') TrtVar='Placebo';
            when ('Total')   TrtVar='Total';
            otherwise       TrtVar='';
        end;

        /* Format count and percentage */
        Result = cat(strip(put(n,3.0)), ' (', strip(put(Percent,5.1)), '%)');

        /* Assign ordering for the overall row */
        %if %upcase(&rowtype.) = ALL %then %do;
            RowOrd = 0;
            RowSeq = 0;
        %end;
    run;
%mend prepare_teae_report;
