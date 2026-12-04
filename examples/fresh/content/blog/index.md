---
title: Archive
layout: base
paginate: 2
collectionSrc: blog
---
# Archive

{% for post in pagination.pages %}
- [{{ post.title }}]({{ page.root }}{{ post.url }}) — {{ post.date }}
{% endfor %}

{% if pagination.prev or pagination.next %}
<nav class="pagination">
  {% if pagination.prev %}<a rel="prev" href="{{ page.root | safe }}{{ pagination.prev | safe }}">Newer</a>{% endif %}
  {% if pagination.next %}<a rel="next" href="{{ page.root | safe }}{{ pagination.next | safe }}">Older</a>{% endif %}
</nav>
{% endif %}
