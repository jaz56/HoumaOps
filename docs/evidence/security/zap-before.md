# ZAP Scanning Report

ZAP by [Checkmarx](https://checkmarx.com/).


## Summary of Alerts

| Risk Level | Number of Alerts |
| --- | --- |
| High | 0 |
| Medium | 0 |
| Low | 1 |
| Informational | 1 |




## Insights

| Level | Reason | Site | Description | Statistic |
| --- | --- | --- | --- | --- |
| Info | Informational | http://houmaops-ci-control-plane:30800 | Percentage of responses with status code 2xx | 1 % |
| Info | Informational | http://houmaops-ci-control-plane:30800 | Percentage of responses with status code 4xx | 98 % |
| Info | Informational | http://houmaops-ci-control-plane:30800 | Percentage of endpoints with content type application/json | 94 % |
| Info | Informational | http://houmaops-ci-control-plane:30800 | Percentage of endpoints with content type text/plain | 5 % |
| Info | Informational | http://houmaops-ci-control-plane:30800 | Percentage of endpoints with method GET | 47 % |
| Info | Informational | http://houmaops-ci-control-plane:30800 | Percentage of endpoints with method POST | 52 % |
| Info | Informational | http://houmaops-ci-control-plane:30800 | Count of total endpoints | 17    |







## Alerts

| Name | Risk Level | Number of Instances |
| --- | --- | --- |
| X-Content-Type-Options Header Missing | Low | 4 |
| A Client Error response code was returned by the server | Informational | 14 |




## Alert Detail



### [ X-Content-Type-Options Header Missing ](https://www.zaproxy.org/docs/alerts/10021/)



##### Low (Medium)

### Description

The Anti-MIME-Sniffing header X-Content-Type-Options was not set to 'nosniff'. This allows older versions of Internet Explorer and Chrome to perform MIME-sniffing on the response body, potentially causing the response body to be interpreted and displayed as a content type other than the declared content type. Current (early 2014) and legacy versions of Firefox will use the declared content type (if one is set), rather than performing MIME-sniffing.

* URL: http://houmaops-ci-control-plane:30800/health
  * Node Name: `http://houmaops-ci-control-plane:30800/health`
  * Method: `GET`
  * Parameter: `x-content-type-options`
  * Attack: ``
  * Evidence: ``
  * Other Info: `This issue still applies to error type pages (401, 403, 500, etc.) as those pages are often still affected by injection issues, in which case there is still concern for browsers sniffing pages away from their actual content type.
At "High" threshold this scan rule will not alert on client or server error responses.`
* URL: http://houmaops-ci-control-plane:30800/metrics
  * Node Name: `http://houmaops-ci-control-plane:30800/metrics`
  * Method: `GET`
  * Parameter: `x-content-type-options`
  * Attack: ``
  * Evidence: ``
  * Other Info: `This issue still applies to error type pages (401, 403, 500, etc.) as those pages are often still affected by injection issues, in which case there is still concern for browsers sniffing pages away from their actual content type.
At "High" threshold this scan rule will not alert on client or server error responses.`
* URL: http://houmaops-ci-control-plane:30800/openapi.json
  * Node Name: `http://houmaops-ci-control-plane:30800/openapi.json`
  * Method: `GET`
  * Parameter: `x-content-type-options`
  * Attack: ``
  * Evidence: ``
  * Other Info: `This issue still applies to error type pages (401, 403, 500, etc.) as those pages are often still affected by injection issues, in which case there is still concern for browsers sniffing pages away from their actual content type.
At "High" threshold this scan rule will not alert on client or server error responses.`
* URL: http://houmaops-ci-control-plane:30800/status
  * Node Name: `http://houmaops-ci-control-plane:30800/status`
  * Method: `GET`
  * Parameter: `x-content-type-options`
  * Attack: ``
  * Evidence: ``
  * Other Info: `This issue still applies to error type pages (401, 403, 500, etc.) as those pages are often still affected by injection issues, in which case there is still concern for browsers sniffing pages away from their actual content type.
At "High" threshold this scan rule will not alert on client or server error responses.`


Instances: 4

### Solution

Ensure that the application/web server sets the Content-Type header appropriately, and that it sets the X-Content-Type-Options header to 'nosniff' for all web pages.
If possible, ensure that the end user uses a standards-compliant and modern web browser that does not perform MIME-sniffing at all, or that can be directed by the web application/web server to not perform MIME-sniffing.

### Reference


* [ https://learn.microsoft.com/en-us/previous-versions/windows/internet-explorer/ie-developer/compatibility/gg622941(v=vs.85) ](https://learn.microsoft.com/en-us/previous-versions/windows/internet-explorer/ie-developer/compatibility/gg622941(v=vs.85))
* [ https://community.owasp.org/Security_Headers ](https://community.owasp.org/Security_Headers)


#### CWE Id: [ 693 ](https://cwe.mitre.org/data/definitions/693.html)


#### WASC Id: 15

#### Source ID: 3

### [ A Client Error response code was returned by the server ](https://www.zaproxy.org/docs/alerts/100000/)



##### Informational (High)

### Description

A response code of 422 was returned by the server.
This may indicate that the application is failing to handle unexpected input correctly.
Raised by the 'Alert on HTTP Response Code Error' script

* URL: http://houmaops-ci-control-plane:30800
  * Node Name: `http://houmaops-ci-control-plane:30800`
  * Method: `GET`
  * Parameter: ``
  * Attack: ``
  * Evidence: `404`
  * Other Info: ``
* URL: http://houmaops-ci-control-plane:30800/
  * Node Name: `http://houmaops-ci-control-plane:30800/`
  * Method: `GET`
  * Parameter: ``
  * Attack: ``
  * Evidence: `404`
  * Other Info: ``
* URL: http://houmaops-ci-control-plane:30800/5811208382521969170
  * Node Name: `http://houmaops-ci-control-plane:30800/5811208382521969170`
  * Method: `GET`
  * Parameter: ``
  * Attack: ``
  * Evidence: `404`
  * Other Info: ``
* URL: http://houmaops-ci-control-plane:30800/actuator/health
  * Node Name: `http://houmaops-ci-control-plane:30800/actuator/health`
  * Method: `GET`
  * Parameter: ``
  * Attack: ``
  * Evidence: `404`
  * Other Info: ``
* URL: http://houmaops-ci-control-plane:30800/incidents%3Fhouma=
  * Node Name: `http://houmaops-ci-control-plane:30800/incidents (houma)`
  * Method: `GET`
  * Parameter: ``
  * Attack: ``
  * Evidence: `422`
  * Other Info: ``
* URL: http://houmaops-ci-control-plane:30800/computeMetadata/v1/
  * Node Name: `http://houmaops-ci-control-plane:30800/computeMetadata/v1/ ()({houma,service,up,reporter,at})`
  * Method: `POST`
  * Parameter: ``
  * Attack: ``
  * Evidence: `404`
  * Other Info: ``
* URL: http://houmaops-ci-control-plane:30800/latest/meta-data/
  * Node Name: `http://houmaops-ci-control-plane:30800/latest/meta-data/ ()({houma,service,up,reporter,at})`
  * Method: `POST`
  * Parameter: ``
  * Attack: ``
  * Evidence: `404`
  * Other Info: ``
* URL: http://houmaops-ci-control-plane:30800/metadata/instance
  * Node Name: `http://houmaops-ci-control-plane:30800/metadata/instance ()({houma,service,up,reporter,at})`
  * Method: `POST`
  * Parameter: ``
  * Attack: ``
  * Evidence: `404`
  * Other Info: ``
* URL: http://houmaops-ci-control-plane:30800/metadata/v1
  * Node Name: `http://houmaops-ci-control-plane:30800/metadata/v1 ()({houma,service,up,reporter,at})`
  * Method: `POST`
  * Parameter: ``
  * Attack: ``
  * Evidence: `404`
  * Other Info: ``
* URL: http://houmaops-ci-control-plane:30800/opc/v1/instance/
  * Node Name: `http://houmaops-ci-control-plane:30800/opc/v1/instance/ ()({houma,service,up,reporter,at})`
  * Method: `POST`
  * Parameter: ``
  * Attack: ``
  * Evidence: `404`
  * Other Info: ``
* URL: http://houmaops-ci-control-plane:30800/opc/v2/instance/
  * Node Name: `http://houmaops-ci-control-plane:30800/opc/v2/instance/ ()({houma,service,up,reporter,at})`
  * Method: `POST`
  * Parameter: ``
  * Attack: ``
  * Evidence: `404`
  * Other Info: ``
* URL: http://houmaops-ci-control-plane:30800/openstack/latest/meta_data.json
  * Node Name: `http://houmaops-ci-control-plane:30800/openstack/latest/meta_data.json ()({houma,service,up,reporter,at})`
  * Method: `POST`
  * Parameter: ``
  * Attack: ``
  * Evidence: `404`
  * Other Info: ``
* URL: http://houmaops-ci-control-plane:30800/reports
  * Node Name: `http://houmaops-ci-control-plane:30800/reports ()({houma,service,up,reporter,at})`
  * Method: `POST`
  * Parameter: ``
  * Attack: ``
  * Evidence: `422`
  * Other Info: ``
* URL: http://houmaops-ci-control-plane:30800/reports/
  * Node Name: `http://houmaops-ci-control-plane:30800/reports/ ()({houma,service,up,reporter,at})`
  * Method: `POST`
  * Parameter: ``
  * Attack: ``
  * Evidence: `422`
  * Other Info: ``


Instances: 14

### Solution



### Reference



#### CWE Id: [ 388 ](https://cwe.mitre.org/data/definitions/388.html)


#### WASC Id: 20

#### Source ID: 4


