CLASS zcl_stock_quote DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    TYPES: BEGIN OF ty_quote,
             name  TYPE zst_stock-description,
             price TYPE zst_stock-price_eur,
             info  TYPE zst_stock-quote_info,
           END OF ty_quote.
    CLASS-METHODS lookup IMPORTING isin TYPE zst_stock-isin
                         RETURNING VALUE(quote) TYPE ty_quote.
  PRIVATE SECTION.
    TYPES: BEGIN OF ty_meta,
             long_name          TYPE string,
             short_name         TYPE string,
             currency           TYPE string,
             regular_market_price TYPE decfloat34,
             regular_market_time  TYPE int8,
           END OF ty_meta,
           BEGIN OF ty_result,
             meta TYPE ty_meta,
           END OF ty_result,
           BEGIN OF ty_chart,
             result TYPE STANDARD TABLE OF ty_result WITH EMPTY KEY,
           END OF ty_chart,
           BEGIN OF ty_response,
             chart TYPE ty_chart,
           END OF ty_response,
           BEGIN OF ty_listing,
             symbol TYPE string,
             longname TYPE string,
             shortname TYPE string,
             is_yahoo_finance TYPE abap_bool,
           END OF ty_listing,
           BEGIN OF ty_search,
             quotes TYPE STANDARD TABLE OF ty_listing WITH EMPTY KEY,
           END OF ty_search.
    CLASS-METHODS get_json IMPORTING host TYPE string path TYPE string query TYPE string
                           RETURNING VALUE(json) TYPE string RAISING cx_static_check.
    CLASS-METHODS market IMPORTING symbol TYPE string
                         RETURNING VALUE(meta) TYPE ty_meta RAISING cx_static_check.
    CLASS-METHODS valid IMPORTING code TYPE string RETURNING VALUE(ok) TYPE abap_bool.
ENDCLASS.

CLASS zcl_stock_quote IMPLEMENTATION.
  METHOD get_json.
    DATA(client) = cl_web_http_client_manager=>create_by_http_destination(
      cl_http_destination_provider=>create_by_url( i_url = host ) ).
    DATA(request) = client->get_http_request( ).
    request->set_uri_path( i_uri_path = path ).
    request->set_query( query = query ).
    request->set_header_field( i_name = 'User-Agent' i_value = 'Mozilla/5.0' ).
    DATA(response) = client->execute( i_method = if_web_http_client=>get i_timeout = 5 ).
    IF response->get_status( )-code = 200.
      json = response->get_text( ).
    ENDIF.
    client->close( ).
  ENDMETHOD.

  METHOD market.
    DATA data_out TYPE ty_response.
    DATA(json) = get_json( host = 'https://query1.finance.yahoo.com'
                           path = |/v8/finance/chart/{ symbol }|
                           query = 'interval=1d&range=1d' ).
    CHECK json IS NOT INITIAL.
    xco_cp_json=>data->from_string( json )->apply( VALUE #(
      ( xco_cp_json=>transformation->camel_case_to_underscore )
    ) )->write_to( REF #( data_out ) ).
    meta = data_out-chart-result[ 1 ]-meta.
  ENDMETHOD.

  METHOD valid.
    CONSTANTS alphabet TYPE string VALUE '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ'.
    CHECK strlen( code ) = 12 AND code CO alphabet AND code+11(1) CO '0123456789'
          AND code(2) CO 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'.
    " Expand letters to 10..35 before applying the Luhn checksum.
    DATA digits TYPE string.
    DO 12 TIMES.
      DATA(pos) = sy-index - 1.
      digits = |{ digits }{ find( val = alphabet sub = code+pos(1) ) }|.
    ENDDO.
    DATA total TYPE i.
    DO strlen( digits ) TIMES.
      pos = strlen( digits ) - sy-index.
      DATA(n) = CONV i( digits+pos(1) ).
      IF sy-index MOD 2 = 0.
        n = n * 2.
      ENDIF.
      total = total + n DIV 10 + n MOD 10.
    ENDDO.
    ok = xsdbool( total MOD 10 = 0 ).
  ENDMETHOD.

  METHOD lookup.
    DATA search TYPE ty_search.
    DATA amount TYPE p LENGTH 15 DECIMALS 4.
    DATA(code) = to_upper( CONV string( isin ) ).
    quote-info = 'Invalid ISIN'.
    CHECK valid( code ) = abap_true.
    quote-info = 'Listing lookup unavailable. Try again later.'.
    TRY.
        DATA(json) = get_json( host = 'https://query2.finance.yahoo.com'
                               path = '/v1/finance/search'
                               query = |q={ code }&newsCount=0| ).
        CHECK json IS NOT INITIAL.
        xco_cp_json=>data->from_string( json )->apply( VALUE #(
          ( xco_cp_json=>transformation->camel_case_to_underscore )
          ( xco_cp_json=>transformation->boolean_to_abap_bool )
        ) )->write_to( REF #( search ) ).
        READ TABLE search-quotes INTO DATA(listing) WITH KEY is_yahoo_finance = abap_true.
        IF sy-subrc <> 0 OR listing-symbol IS INITIAL.
          quote-info = 'No listing found'.
          RETURN.
        ENDIF.
        quote-name = COND #( WHEN listing-longname IS NOT INITIAL THEN listing-longname
                             ELSE listing-shortname ).
        quote-info = 'Quote unavailable'.
        CHECK listing-symbol CO 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789.-_=^'.
        DATA(meta) = market( listing-symbol ).
        IF listing-longname IS INITIAL AND meta-long_name IS NOT INITIAL.
          quote-name = meta-long_name.
        ELSEIF quote-name IS INITIAL.
          quote-name = meta-short_name.
        ENDIF.
        IF quote-name IS INITIAL.
          quote-info = 'No stock name found for this ISIN'.
          RETURN.
        ENDIF.
        CHECK meta-regular_market_price > 0 AND meta-regular_market_time > 0.
        DATA(price) = meta-regular_market_price.
        DATA(currency) = meta-currency.
        CASE currency.
          WHEN 'GBp' OR 'ZAc' OR 'ILA'.
            price = price / 100.
            currency = SWITCH #( currency WHEN 'GBp' THEN 'GBP' WHEN 'ZAc' THEN 'ZAR' ELSE 'ILS' ).
        ENDCASE.
        CHECK strlen( currency ) = 3 AND currency CO 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'.
        IF currency <> 'EUR'.
          DATA(fx) = market( |{ currency }EUR=X| ).
          CHECK fx-currency = 'EUR' AND fx-regular_market_price > 0.
          price = price * fx-regular_market_price.
        ENDIF.
        DATA(stamp) = cl_abap_tstmp=>add( tstmp = CONV timestamp( '19700101000000' )
                                           secs = meta-regular_market_time ).
        DATA(raw) = CONV string( CONV timestamp( stamp ) ).
        amount = price.
        quote-info = |{ listing-symbol } / { meta-currency } / { raw(4) }-{ raw+4(2) }-{ raw+6(2) } { raw+8(2) }:{ raw+10(2) }|.
        quote-price = |{ amount NUMBER = RAW }|.
      CATCH cx_root.
        IF quote-name IS INITIAL.
          quote-info = 'Listing lookup unavailable. Try again later.'.
        ENDIF.
    ENDTRY.
  ENDMETHOD.
ENDCLASS.
