{% docs ga360_traffic_pk %}
Numerical Identifier to uniquely identify each row of ecomm traffic data 
against traffic date, brand and platform.
{% enddocs %}

{% docs ga360_brand %}
This field represents the JCrew Group brand to which the ecomm traffic information belongs - JC, FA, MW
{% enddocs %}

{% docs ga360_traffic_date %}
This field represents the ecomm traffic date in format YYYY/MM/DD
{% enddocs %}

{% docs ga360_traffic_platform %}
This field identifies the platform from which we received the ecomm traffic - iOS app, Android app or Web. 
'Web' includes traffic from a web browser of a device (computer, mobile, ipad etc)
While 'iOS' or 'Android' indicate traffic specifically from brand's app.
That is why we see only web traffic for Factory brand since it doesn't have an app. (as of March'25) 
We also don't see Android traffic for JC brand since JC only has iOS app. (as of March'25)
We see iOS and Android both for MW brand since MW has an app in both the app stores. (as of March'25) 
{% enddocs %}

{% docs ga360_traffic_count %}
This field stores the count of all the sessions on a specific date seggregated by brand and platform.
Session is a group of user interactions with the site/app
that take place within a time frame. 
For example a single session or traffic count can contain 
multiple page views, events, interactions and ecomm transactions.
{% enddocs %}

{% docs ga360_traffic_country %}
Name of the country to which the ecomm traffic data belongs
{% enddocs %}

{% docs ga360_updated_at %}
Indicates the timestamp at which the record was created in the source system.
{% enddocs %}