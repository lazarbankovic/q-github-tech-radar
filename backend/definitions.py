"""Thoughtworks Technology Radar definitions, quoted verbatim.

Source: https://www.thoughtworks.com/radar/faq (retrieved 2026-12-22).
The current FAQ names the outer ring "Caution" (older material calls it "Hold").
"""

SOURCE_URL = "https://www.thoughtworks.com/radar/faq"

QUADRANTS = {
    "Techniques": (
        "These include elements of a software development process, such as experience "
        "design; and ways of structuring software, such as microservices."
    ),
    "Platforms": (
        "Things that we build software on top of such as mobile technologies like Android, "
        "virtual platforms like the JVM, or generic kinds of platforms like hybrid clouds."
    ),
    "Tools": (
        "These can be components, such as databases, software development tools, such as "
        "versions' control systems; or more generic categories of tools, such as the notion "
        "of polyglot persistence."
    ),
    "Languages & Frameworks": (
        "These include programming languages like Java and Python but today primarily focus "
        "on frameworks like Gradle, Jetpack, and React.js."
    ),
}

# Ordered from the centre outwards.
RINGS = {
    "Adopt": (
        "The Adopt ring represents blips that we think you should seriously consider using. "
        "We don't say that you should use these for every project; any tool should only be "
        "used in an appropriate context. However we do think that a blip in the Adopt ring "
        "represents something where there's no doubt that it's proven and mature for use."
    ),
    "Trial": (
        "The Trial ring is for blips that we think are ready for use, but not as completely "
        "proven as those in the Adopt ring. So for most organizations we think you should use "
        "these on a trial basis, to decide whether they should be part of your toolkit. We've "
        "used trial blips in production, but we realize that readers may be more cautious than us."
    ),
    "Assess": (
        "The Assess ring are things to look at closely, but not necessarily trial yet — unless "
        "you think they would be a particularly good fit for you. Typically, blips in the "
        "Assess ring are things that we think are interesting and worth keeping an eye on."
    ),
    "Caution": (
        "The Caution ring is for things that, even though they may be accepted in the industry, "
        "we haven't had a good experience with. Therefore we are calling them out to warn you "
        "that you may run into trouble with them as well. Sometimes it means we think they're "
        "irredeemably flawed; or just being misused. We do place things in the Caution ring "
        "that we wish the industry wouldn't use."
    ),
}

RULES_OF_THUMB = (
    "We can only put blips into the Trial ring when we have experience of using that blip for "
    "production software. [...] For the Adopt ring, we only include items when we think it "
    "would be a poor and potentially irresponsible choice not to use them given the appropriate "
    "project context."
)

POSITION = (
    "Given that many blips could be in a couple of different quadrants, we don't worry too much "
    "about which quadrant a blip ends up in, and pay no heed to its angular position within the "
    "quadrant. In contrast, we do pay attention to the radial position. If we place a blip in "
    "the Trial ring but close to the Adopt ring, this means that we're increasingly confident "
    "in its potential."
)
