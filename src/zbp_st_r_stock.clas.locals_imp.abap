CLASS lhc_Stock DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    METHODS get_global_authorizations FOR GLOBAL AUTHORIZATION
      IMPORTING REQUEST requested_authorizations FOR Stock RESULT result.


    METHODS fetchQuote FOR DETERMINE ON MODIFY
      IMPORTING keys FOR Stock~fetchQuote.
    METHODS validateISIN FOR VALIDATE ON SAVE
      IMPORTING keys FOR Stock~validateISIN.
    METHODS assessPrice FOR DETERMINE ON MODIFY
      IMPORTING keys FOR Stock~assessPrice.
    METHODS validateLimits FOR VALIDATE ON SAVE
      IMPORTING keys FOR Stock~validateLimits.
    METHODS refreshPrices FOR MODIFY
      IMPORTING keys FOR ACTION Stock~refreshPrices.
    METHODS update_quotes IMPORTING stocks TYPE TABLE FOR READ IMPORT zst_r_stock
                                    refreshing TYPE abap_bool DEFAULT abap_false.
ENDCLASS.

CLASS lhc_Stock IMPLEMENTATION.

  METHOD get_global_authorizations.
    IF requested_authorizations-%action-refreshPrices = if_abap_behv=>mk-on.
      result-%action-refreshPrices = if_abap_behv=>auth-allowed.
    ENDIF.
    IF requested_authorizations-%create = if_abap_behv=>mk-on.
      result-%create = if_abap_behv=>auth-allowed.
    ENDIF.
    IF requested_authorizations-%update = if_abap_behv=>mk-on.
      result-%update = if_abap_behv=>auth-allowed.
    ENDIF.
    IF requested_authorizations-%delete = if_abap_behv=>mk-on.
      result-%delete = if_abap_behv=>auth-allowed.
    ENDIF.
  ENDMETHOD.

  METHOD fetchQuote.
    update_quotes( CORRESPONDING #( keys ) ).
  ENDMETHOD.

  METHOD refreshPrices.
    SELECT StockUUID FROM zst_r_stock INTO TABLE @DATA(stocks).
    update_quotes( stocks = CORRESPONDING #( stocks ) refreshing = abap_true ).
  ENDMETHOD.

  METHOD validateISIN.
    " Reuse the determination result to avoid a second external request.
    READ ENTITIES OF zst_r_stock IN LOCAL MODE
      ENTITY Stock FIELDS ( Description QuoteInfo ) WITH CORRESPONDING #( keys )
      RESULT DATA(entries).
    LOOP AT entries INTO DATA(entry) WHERE Description IS INITIAL.
      APPEND VALUE #( %tky = entry-%tky ) TO failed-stock.
      APPEND VALUE #( %tky = entry-%tky %element-ISIN = if_abap_behv=>mk-on
                      %msg = new_message_with_text(
                        severity = if_abap_behv_message=>severity-error
                        text = CONV string( entry-QuoteInfo ) ) ) TO reported-stock.
    ENDLOOP.
  ENDMETHOD.

  METHOD validateLimits.
    READ ENTITIES OF zst_r_stock IN LOCAL MODE
      ENTITY Stock FIELDS ( LowerEUR UpperEUR ) WITH CORRESPONDING #( keys )
      RESULT DATA(entries).
    LOOP AT entries INTO DATA(entry).
      DATA(message) = CONV string( '' ).
      IF entry-LowerEUR < 0 OR entry-UpperEUR < 0.
        message = 'Enter positive EUR limits or zero to clear a limit.'.
      ELSEIF entry-UpperEUR > 0 AND entry-LowerEUR > entry-UpperEUR.
        message = 'The lower limit cannot exceed the upper limit.'.
      ELSE.
        CONTINUE.
      ENDIF.
      APPEND VALUE #( %tky = entry-%tky ) TO failed-stock.
      APPEND VALUE #( %tky = entry-%tky
                      %element-LowerEUR = if_abap_behv=>mk-on
                      %element-UpperEUR = if_abap_behv=>mk-on
                      %msg = new_message_with_text(
                        severity = if_abap_behv_message=>severity-error
                        text = message ) ) TO reported-stock.
    ENDLOOP.
  ENDMETHOD.

  METHOD assessPrice.
    READ ENTITIES OF zst_r_stock IN LOCAL MODE
      ENTITY Stock FIELDS ( PriceEUR LowerEUR UpperEUR ) WITH CORRESPONDING #( keys )
      RESULT DATA(entries).
    DATA changes TYPE TABLE FOR UPDATE zst_r_stock.
    LOOP AT entries INTO DATA(entry).
      DATA(status) = VALUE zst_stock-price_status( ).
      DATA(color) = VALUE zst_stock-price_criticality( ).
      IF entry-LowerEUR < 0 OR entry-UpperEUR < 0 OR
         ( entry-UpperEUR > 0 AND entry-LowerEUR > entry-UpperEUR ).
        status = 'Check limits'.
      ELSEIF entry-PriceEUR IS INITIAL.
        status = 'No quote'.
      ELSE.
        " Compare scaled amounts so the inclusive five percent boundary is exact.
        DATA(price) = CONV decfloat34( entry-PriceEUR ).
        IF entry-LowerEUR > 0 AND price < entry-LowerEUR.
          color = 1.
          status = '● Below lower limit'.
        ELSEIF entry-UpperEUR > 0 AND price > entry-UpperEUR.
          color = 1.
          status = '● Above upper limit'.
        ELSEIF entry-LowerEUR > 0 AND price * 100 <= entry-LowerEUR * 105.
          color = 2.
          status = '● Near lower limit'.
        ELSEIF entry-UpperEUR > 0 AND price * 100 >= entry-UpperEUR * 95.
          color = 2.
          status = '● Near upper limit'.
        ELSE.
          color = 3.
          status = COND #( WHEN entry-LowerEUR = 0 AND entry-UpperEUR = 0
                           THEN '● No limits' ELSE '● In range' ).
        ENDIF.
      ENDIF.
      APPEND VALUE #( %tky = entry-%tky PriceStatus = status PriceCriticality = color ) TO changes.
    ENDLOOP.
    MODIFY ENTITIES OF zst_r_stock IN LOCAL MODE
      ENTITY Stock UPDATE FIELDS ( PriceStatus PriceCriticality ) WITH changes.
  ENDMETHOD.

  METHOD update_quotes.
    READ ENTITIES OF zst_r_stock IN LOCAL MODE
      ENTITY Stock FIELDS ( ISIN Description ) WITH stocks RESULT DATA(entries).
    DATA changes TYPE TABLE FOR UPDATE zst_r_stock.
    LOOP AT entries INTO DATA(entry).
      DATA(quote) = zcl_stock_quote=>lookup( entry-ISIN ).
      IF refreshing = abap_true AND quote-name IS INITIAL.
        quote-name = entry-Description.
      ENDIF.
      APPEND VALUE #( %tky = entry-%tky Description = quote-name
                      PriceEUR = quote-price QuoteInfo = quote-info ) TO changes.
    ENDLOOP.
    MODIFY ENTITIES OF zst_r_stock IN LOCAL MODE
      ENTITY Stock UPDATE FIELDS ( Description PriceEUR QuoteInfo ) WITH changes.
  ENDMETHOD.
ENDCLASS.
