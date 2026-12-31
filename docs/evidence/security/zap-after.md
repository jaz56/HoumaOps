# ZAP Scanning Report

ZAP by [Checkmarx](https://checkmarx.com/).


## Summary of Alerts

| Risk Level | Number of Alerts |
| --- | --- |
| High | 0 |
| Medium | 0 |
| Low | 0 |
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
| A Client Error response code was returned by the server | Informational | 14 |




## Alert Detail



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
* URL: http://houmaops-ci-control-plane:30800/8630185642364674506
  * Node Name: `http://houmaops-ci-control-plane:30800/8630185642364674506`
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


