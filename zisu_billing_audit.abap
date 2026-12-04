REPORT zisu_billing_audit.

" Synthetic electricity billing audit for a classic ABAP system.
" The example models one cumulative register per installation.
TYPES ty_installation TYPE c LENGTH 12.
TYPES ty_tariff_id TYPE c LENGTH 10.
TYPES ty_quantity TYPE p LENGTH 9 DECIMALS 3.
TYPES ty_money TYPE p LENGTH 9 DECIMALS 2.
TYPES ty_percent TYPE p LENGTH 5 DECIMALS 2.
TYPES ty_read_type TYPE c LENGTH 1.
TYPES ty_status TYPE c LENGTH 5.
TYPES ty_code TYPE c LENGTH 24.

TYPES: BEGIN OF ty_reading,
         installation      TYPE ty_installation,
         tariff            TYPE ty_tariff_id,
         period_start      TYPE d,
         period_end        TYPE d,
         previous_register TYPE ty_quantity,
         current_register  TYPE ty_quantity,
         multiplier        TYPE ty_quantity,
         baseline_kwh      TYPE ty_quantity,
         billed_amount     TYPE ty_money,
         read_type         TYPE ty_read_type,
       END OF ty_reading,
       ty_readings TYPE STANDARD TABLE OF ty_reading WITH EMPTY KEY.

TYPES: BEGIN OF ty_tariff,
         tariff       TYPE ty_tariff_id,
         first_limit  TYPE ty_quantity,
         second_limit TYPE ty_quantity,
         first_rate   TYPE ty_money,
         second_rate  TYPE ty_money,
         third_rate   TYPE ty_money,
         fixed_charge TYPE ty_money,
       END OF ty_tariff,
       ty_tariffs TYPE HASHED TABLE OF ty_tariff WITH UNIQUE KEY tariff.

TYPES: BEGIN OF ty_result,
         installation  TYPE ty_installation,
         tariff        TYPE ty_tariff_id,
         period_start  TYPE d,
         period_end    TYPE d,
         read_type     TYPE ty_read_type,
         usage_kwh     TYPE ty_quantity,
         baseline_kwh  TYPE ty_quantity,
         billed_inr    TYPE ty_money,
         expected_inr  TYPE ty_money,
         variance_inr  TYPE ty_money,
         status        TYPE ty_status,
         finding_code  TYPE ty_code,
         details       TYPE c LENGTH 150,
       END OF ty_result,
       ty_results TYPE STANDARD TABLE OF ty_result WITH EMPTY KEY.

TYPES: BEGIN OF ty_period_count,
         installation TYPE ty_installation,
         period_start TYPE d,
         period_end   TYPE d,
         row_count    TYPE i,
       END OF ty_period_count,
       ty_period_counts TYPE HASHED TABLE OF ty_period_count
         WITH UNIQUE KEY installation period_start period_end.

PARAMETERS: p_inst TYPE ty_installation,
            p_pct  TYPE ty_percent DEFAULT '50.00',
            p_diff TYPE ty_money DEFAULT '1.00',
            p_flag AS CHECKBOX DEFAULT space.

CLASS lcl_demo_data DEFINITION FINAL.
  PUBLIC SECTION.
    CLASS-METHODS get_tariffs RETURNING VALUE(rt_tariffs) TYPE ty_tariffs.
    CLASS-METHODS get_readings RETURNING VALUE(rt_readings) TYPE ty_readings.
ENDCLASS.

CLASS lcl_audit DEFINITION FINAL.
  PUBLIC SECTION.
    CONSTANTS: c_pass  TYPE ty_status VALUE 'PASS',
               c_warn  TYPE ty_status VALUE 'WARN',
               c_error TYPE ty_status VALUE 'ERROR'.
    METHODS constructor
      IMPORTING
        it_tariffs TYPE ty_tariffs
        iv_pct     TYPE ty_percent
        iv_diff    TYPE ty_money.
    METHODS run
      IMPORTING it_readings       TYPE ty_readings
      RETURNING VALUE(rt_results) TYPE ty_results.
  PRIVATE SECTION.
    DATA mt_tariffs TYPE ty_tariffs.
    DATA mv_pct TYPE ty_percent.
    DATA mv_diff TYPE ty_money.
    METHODS inspect
      IMPORTING
        is_reading       TYPE ty_reading
        iv_period_count  TYPE i
      RETURNING VALUE(rs_result) TYPE ty_result.
    METHODS calculate_charge
      IMPORTING
        is_tariff        TYPE ty_tariff
        iv_usage         TYPE ty_quantity
      RETURNING VALUE(rv_charge) TYPE ty_money.
ENDCLASS.

CLASS lcl_output DEFINITION FINAL.
  PUBLIC SECTION.
    CLASS-METHODS display CHANGING ct_results TYPE ty_results.
ENDCLASS.

CLASS lcl_demo_data IMPLEMENTATION.
  METHOD get_tariffs.
    " Slab limits are cumulative. Rates and fixed charges are in INR.
    rt_tariffs = VALUE #(
      ( tariff = 'RES' first_limit = 100 second_limit = 300
        first_rate = '3.00' second_rate = '4.50'
        third_rate = '6.00' fixed_charge = '50.00' )
      ( tariff = 'COM' first_limit = 150 second_limit = 350
        first_rate = '5.00' second_rate = '6.50'
        third_rate = '8.00' fixed_charge = '100.00' ) ).
  ENDMETHOD.

  METHOD get_readings.
    rt_readings = VALUE #(
      period_start = '20261101' period_end = '20261130'
      multiplier = 1 read_type = 'A'
      ( installation = 'INST000001' tariff = 'RES'
        previous_register = 1000 current_register = 1150
        baseline_kwh = 140 billed_amount = '575.00' )
      ( installation = 'INST000002' tariff = 'RES'
        previous_register = 900 current_register = 1050
        baseline_kwh = 140 billed_amount = '625.00' )
      ( installation = 'INST000003' tariff = 'RES'
        previous_register = 300 current_register = 550
        baseline_kwh = 100 billed_amount = '1025.00' )
      ( installation = 'INST000004' tariff = 'RES'
        previous_register = 200 current_register = 280
        baseline_kwh = 80 billed_amount = '290.00' read_type = 'E' )
      ( installation = 'INST000005' tariff = 'RES'
        previous_register = 400 current_register = 150
        baseline_kwh = 110 billed_amount = '0.00' )
      ( installation = 'INST000006' tariff = 'UNKNOWN'
        previous_register = 200 current_register = 260
        baseline_kwh = 60 billed_amount = '230.00' )
      ( installation = 'INST000007' tariff = 'COM'
        previous_register = 500 current_register = 700 multiplier = 2
        baseline_kwh = 390 billed_amount = '2550.00' )
      ( installation = 'INST000008' tariff = 'RES'
        previous_register = 660 current_register = 660
        baseline_kwh = 50 billed_amount = '50.00' )
      ( installation = 'INST000009' tariff = 'RES'
        previous_register = 50 current_register = 100
        baseline_kwh = 50 billed_amount = '200.00' multiplier = 0 )
      ( installation = 'INST000010' tariff = 'RES'
        previous_register = 20 current_register = 100
        baseline_kwh = 80 billed_amount = '290.00' )
      ( installation = 'INST000010' tariff = 'RES'
        previous_register = 20 current_register = 100
        baseline_kwh = 80 billed_amount = '290.00' ) ).
  ENDMETHOD.
ENDCLASS.

CLASS lcl_audit IMPLEMENTATION.
  METHOD constructor.
    mt_tariffs = it_tariffs.
    mv_pct = iv_pct.
    mv_diff = iv_diff.
  ENDMETHOD.

  METHOD run.
    DATA lt_period_counts TYPE ty_period_counts.
    LOOP AT it_readings INTO DATA(ls_reading).
      COLLECT VALUE ty_period_count(
        installation = ls_reading-installation
        period_start = ls_reading-period_start
        period_end   = ls_reading-period_end
        row_count    = 1 ) INTO lt_period_counts.
    ENDLOOP.

    LOOP AT it_readings INTO ls_reading.
      DATA(ls_count) = lt_period_counts[
        installation = ls_reading-installation
        period_start = ls_reading-period_start
        period_end   = ls_reading-period_end ].
      APPEND inspect( is_reading = ls_reading
                      iv_period_count = ls_count-row_count ) TO rt_results.
    ENDLOOP.
  ENDMETHOD.

  METHOD inspect.
    rs_result = VALUE #(
      installation = is_reading-installation
      tariff       = is_reading-tariff
      period_start = is_reading-period_start
      period_end   = is_reading-period_end
      read_type    = is_reading-read_type
      baseline_kwh = is_reading-baseline_kwh
      billed_inr   = is_reading-billed_amount
      status       = c_error ).

    IF is_reading-installation IS INITIAL OR
       is_reading-period_start IS INITIAL OR
       is_reading-period_end IS INITIAL OR
       is_reading-period_end < is_reading-period_start.
      rs_result-finding_code = 'INVALID_PERIOD_KEY'.
      rs_result-details = 'Enter an installation and an ordered billing period.'.
      RETURN.
    ENDIF.

    IF iv_period_count > 1.
      rs_result-finding_code = 'DUPLICATE_PERIOD'.
      rs_result-details = 'Multiple rows share this installation and billing period.'.
      RETURN.
    ENDIF.

    IF is_reading-read_type <> 'A' AND is_reading-read_type <> 'E'.
      rs_result-finding_code = 'INVALID_READ_TYPE'.
      rs_result-details = 'Use A for actual readings or E for estimated readings.'.
      RETURN.
    ENDIF.

    IF is_reading-multiplier <= 0.
      rs_result-finding_code = 'INVALID_MULTIPLIER'.
      rs_result-details = 'The register multiplier must be greater than zero.'.
      RETURN.
    ENDIF.

    IF is_reading-previous_register < 0 OR is_reading-current_register < 0.
      rs_result-finding_code = 'NEGATIVE_REGISTER'.
      rs_result-details = 'Register values must be zero or positive.'.
      RETURN.
    ENDIF.

    IF is_reading-current_register < is_reading-previous_register.
      rs_result-finding_code = 'REGISTER_DECREASE'.
      rs_result-details = 'Review possible rollover, meter replacement or reading error.'.
      RETURN.
    ENDIF.

    READ TABLE mt_tariffs INTO DATA(ls_tariff)
      WITH TABLE KEY tariff = is_reading-tariff.
    IF sy-subrc <> 0.
      rs_result-finding_code = 'UNKNOWN_TARIFF'.
      rs_result-details = 'The tariff is missing from the demo tariff catalog.'.
      RETURN.
    ENDIF.

    TRY.
        rs_result-usage_kwh =
          ( is_reading-current_register - is_reading-previous_register ) *
          is_reading-multiplier.
        rs_result-expected_inr = calculate_charge(
          is_tariff = ls_tariff iv_usage = rs_result-usage_kwh ).
        rs_result-variance_inr = rs_result-billed_inr - rs_result-expected_inr.
      CATCH cx_sy_arithmetic_error cx_sy_conversion_overflow.
        CLEAR: rs_result-usage_kwh, rs_result-expected_inr, rs_result-variance_inr.
        rs_result-finding_code = 'AMOUNT_OVERFLOW'.
        rs_result-details = 'The calculated quantity or amount exceeds the report field size.'.
        RETURN.
    ENDTRY.

    rs_result-status = c_warn.
    IF abs( rs_result-variance_inr ) > mv_diff.
      rs_result-finding_code = 'AMOUNT_VARIANCE'.
      rs_result-details = 'The absolute billed amount variance exceeds the INR threshold.'.
    ELSEIF is_reading-read_type = 'E'.
      rs_result-finding_code = 'ESTIMATED_READING'.
      rs_result-details = 'Review the bill after an actual meter reading becomes available.'.
    ELSEIF rs_result-usage_kwh = 0.
      rs_result-finding_code = 'ZERO_CONSUMPTION'.
      rs_result-details = 'The register did not advance during the billing period.'.
    ELSEIF is_reading-baseline_kwh > 0 AND
           CONV decfloat34( rs_result-usage_kwh ) * 100 >
           CONV decfloat34( is_reading-baseline_kwh ) * ( 100 + mv_pct ).
      rs_result-finding_code = 'HIGH_CONSUMPTION'.
      rs_result-details = 'Consumption exceeds the baseline by more than the percentage threshold.'.
    ELSE.
      rs_result-status = c_pass.
      rs_result-finding_code = 'WITHIN_LIMITS'.
      rs_result-details = 'The reading and billed amount passed the configured checks.'.
    ENDIF.
  ENDMETHOD.

  METHOD calculate_charge.
    DATA lv_first TYPE decfloat34.
    DATA lv_second TYPE decfloat34.
    DATA lv_third TYPE decfloat34.

    lv_first = nmin( val1 = iv_usage val2 = is_tariff-first_limit ).
    lv_second = nmax( val1 = 0
                      val2 = nmin( val1 = iv_usage
                                   val2 = is_tariff-second_limit ) - lv_first ).
    lv_third = nmax( val1 = 0 val2 = iv_usage - is_tariff-second_limit ).

    rv_charge = round(
      val = lv_first  * is_tariff-first_rate
          + lv_second * is_tariff-second_rate
          + lv_third  * is_tariff-third_rate
          + is_tariff-fixed_charge
      dec = 2
      mode = cl_abap_math=>round_half_up ).
  ENDMETHOD.
ENDCLASS.

CLASS lcl_output IMPLEMENTATION.
  METHOD display.
    DATA: lv_pass  TYPE i,
          lv_warn  TYPE i,
          lv_error TYPE i.

    LOOP AT ct_results INTO DATA(ls_result).
      CASE ls_result-status.
        WHEN lcl_audit=>c_pass.
          lv_pass = lv_pass + 1.
        WHEN lcl_audit=>c_warn.
          lv_warn = lv_warn + 1.
        WHEN lcl_audit=>c_error.
          lv_error = lv_error + 1.
      ENDCASE.
    ENDLOOP.

    TRY.
        cl_salv_table=>factory(
          IMPORTING r_salv_table = DATA(lo_alv)
          CHANGING  t_table      = ct_results ).
        lo_alv->get_functions( )->set_all( abap_true ).
        lo_alv->get_columns( )->set_optimize( abap_true ).
        lo_alv->get_display_settings( )->set_striped_pattern( abap_true ).
        lo_alv->get_display_settings( )->set_list_header(
          |Billing audit  PASS { lv_pass }  WARN { lv_warn }  ERROR { lv_error }| ).
        lo_alv->display( ).
      CATCH cx_salv_msg INTO DATA(lx_salv).
        DATA(lv_message) = lx_salv->get_text( ).
        MESSAGE lv_message TYPE 'S' DISPLAY LIKE 'E'.
    ENDTRY.
  ENDMETHOD.
ENDCLASS.

AT SELECTION-SCREEN.
  IF p_pct < 0 OR p_diff < 0.
    MESSAGE 'Audit thresholds must be zero or positive.' TYPE 'E'.
  ENDIF.

START-OF-SELECTION.
  DATA(lt_readings) = lcl_demo_data=>get_readings( ).
  IF p_inst IS NOT INITIAL.
    DELETE lt_readings WHERE installation <> p_inst.
  ENDIF.

  DATA(lo_audit) = NEW lcl_audit(
    it_tariffs = lcl_demo_data=>get_tariffs( )
    iv_pct     = p_pct
    iv_diff    = p_diff ).
  DATA(lt_results) = lo_audit->run( lt_readings ).

  IF p_flag = abap_true.
    DELETE lt_results WHERE status = lcl_audit=>c_pass.
  ENDIF.

  IF lt_results IS INITIAL.
    MESSAGE 'No audit rows match the selection.' TYPE 'S'.
    RETURN.
  ENDIF.

  SORT lt_results BY installation period_start period_end.
  lcl_output=>display( CHANGING ct_results = lt_results ).
