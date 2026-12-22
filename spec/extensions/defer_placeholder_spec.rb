require_relative "../support/helper"
require_relative "../support/rails_helper"

RSpec.describe "Props::Template deferment placeholders" do
  before do
    Rails.cache.clear
    @controller.request.path = "/some_url"
  end

  it "uses an empty obj when options are given without a placeholder" do
    json = render(<<~PROPS)
      json.outer do
        json.inner(defer: [:auto, {}]) do
          json.foo 'bar'
        end
      end

      json.deferred json.deferred!
    PROPS

    expect(json).to eql_json({
      outer: {
        inner: {}
      },
      deferred: [
        {url: "/some_url?props_at=outer.inner", path: "outer.inner", type: "auto"}
      ]
    })
  end

  it "merges the key into a custom placeholder on auto deferred array elements" do
    json = render(<<~PROPS)
      json.outer do
        json.inner do
          opts = {
            defer: [:auto, placeholder: {status: 'pending'}],
            key: :id
          }
          json.array! [{id: 1}, {id: 2}], opts do |item|
            json.foo 'bar'
          end
        end
      end

      json.deferred json.deferred!
    PROPS

    expect(json).to eql_json({
      outer: {
        inner: [
          {status: "pending", id: 1},
          {status: "pending", id: 2}
        ]
      },
      deferred: [
        {url: "/some_url?props_at=outer.inner.id%3D1", path: "outer.inner.id=1", type: "auto"},
        {url: "/some_url?props_at=outer.inner.id%3D2", path: "outer.inner.id=2", type: "auto"}
      ]
    })
  end

  it "merges the key into the placeholder on manually deferred array elements" do
    json = render(<<~PROPS)
      json.outer do
        json.inner do
          opts = {
            defer: :manual,
            key: :id
          }
          json.array! [{id: 1}, {id: 2}], opts do |item|
            json.foo 'bar'
          end
        end
      end

      json.deferred json.deferred!
    PROPS

    expect(json).to eql_json({
      outer: {
        inner: [
          {id: 1},
          {id: 2}
        ]
      },
      deferred: [
        {url: "/some_url?props_at=outer.inner.id%3D1", path: "outer.inner.id=1", type: "manual"},
        {url: "/some_url?props_at=outer.inner.id%3D2", path: "outer.inner.id=2", type: "manual"}
      ]
    })
  end

  it "raises when a keyed array element has a placeholder that isn't a Hash" do
    expect {
      render(<<~PROPS)
        json.outer do
          json.inner do
            opts = {
              defer: [:auto, placeholder: []],
              key: :id
            }
            json.array! [{id: 1}], opts do |item|
              json.foo 'bar'
            end
          end
        end
      PROPS
    }.to raise_error(ActionView::Template::Error, /placeholder must be a Hash when key: is set/)
  end
  it "calls a lambda placeholder with each array element" do
    json = render(<<~PROPS)
      json.outer do
        json.inner do
          opts = {
            defer: [:auto, placeholder: ->(item) { {title: item[:title]} }]
          }
          json.array! [{title: 'a'}, {title: 'b'}], opts do |item|
            json.foo 'bar'
          end
        end
      end

      json.deferred json.deferred!
    PROPS

    expect(json).to eql_json({
      outer: {
        inner: [
          {title: "a"},
          {title: "b"}
        ]
      },
      deferred: [
        {url: "/some_url?props_at=outer.inner.0", path: "outer.inner.0", type: "auto"},
        {url: "/some_url?props_at=outer.inner.1", path: "outer.inner.1", type: "auto"}
      ]
    })
  end

  it "merges the key into a lambda placeholder's result" do
    json = render(<<~PROPS)
      json.outer do
        json.inner do
          opts = {
            defer: [:auto, placeholder: ->(item) { {title: item[:title], status: 'pending'} }],
            key: :id
          }
          json.array! [{id: 1, title: 'a'}], opts do |item|
            json.foo 'bar'
          end
        end
      end

      json.deferred json.deferred!
    PROPS

    expect(json).to eql_json({
      outer: {
        inner: [
          {title: "a", status: "pending", id: 1}
        ]
      },
      deferred: [
        {url: "/some_url?props_at=outer.inner.id%3D1", path: "outer.inner.id=1", type: "auto"}
      ]
    })
  end

  it "allows a lambda placeholder to return an array for elements without a key" do
    json = render(<<~PROPS)
      json.outer do
        json.inner do
          opts = {
            defer: [:auto, placeholder: ->(item) { [] }]
          }
          json.array! [1], opts do |item|
            json.foo 'bar'
          end
        end
      end
    PROPS

    expect(json).to eql_json({
      outer: {
        inner: [[]]
      }
    })
  end

  it "raises when a keyed lambda placeholder returns something other than a Hash" do
    expect {
      render(<<~PROPS)
        json.outer do
          json.inner do
            opts = {
              defer: [:auto, placeholder: ->(item) { [] }],
              key: :id
            }
            json.array! [{id: 1}], opts do |item|
              json.foo 'bar'
            end
          end
        end
      PROPS
    }.to raise_error(ActionView::Template::Error, /placeholder must be a Hash when key: is set/)
  end

  it "calls a lambda placeholder with nil outside of an array" do
    json = render(<<~PROPS)
      json.outer do
        json.inner(defer: [:auto, placeholder: ->(item) { {item: item} }]) do
          json.foo 'bar'
        end
      end
    PROPS

    expect(json).to eql_json({
      outer: {
        inner: {item: nil}
      }
    })
  end
  it "passes a failed value along with the deferment" do
    json = render(<<~PROPS)
      json.outer do
        json.inner(defer: [:auto, placeholder: {status: 'pending'}, failed: {status: 'failed'}]) do
          json.foo 'bar'
        end
      end

      json.deferred json.deferred!
    PROPS

    expect(json).to eql_json({
      outer: {
        inner: {status: "pending"}
      },
      deferred: [
        {url: "/some_url?props_at=outer.inner", path: "outer.inner", type: "auto", failed: {status: "failed"}}
      ]
    })
  end

  it "passes a nil failed value when one is given" do
    json = render(<<~PROPS)
      json.outer do
        json.inner(defer: [:auto, failed: nil]) do
          json.foo 'bar'
        end
      end

      json.deferred json.deferred!
    PROPS

    expect(json).to eql_json({
      outer: {
        inner: {}
      },
      deferred: [
        {url: "/some_url?props_at=outer.inner", path: "outer.inner", type: "auto", failed: nil}
      ]
    })
  end

  it "passes a failed value using an options object" do
    json = render(<<~PROPS)
      json.outer do
        json.inner(Props::Options.new.defer(:auto, failed: [])) do
          json.foo 'bar'
        end
      end

      json.deferred json.deferred!
    PROPS

    expect(json).to eql_json({
      outer: {
        inner: {}
      },
      deferred: [
        {url: "/some_url?props_at=outer.inner", path: "outer.inner", type: "auto", failed: []}
      ]
    })
  end

  it "calls a lambda failed value with each array element and merges in the key" do
    json = render(<<~PROPS)
      json.outer do
        json.inner do
          opts = {
            defer: [:auto, failed: ->(item) { {title: item[:title], status: 'failed'} }],
            key: :id
          }
          json.array! [{id: 1, title: 'a'}], opts do |item|
            json.foo 'bar'
          end
        end
      end

      json.deferred json.deferred!
    PROPS

    expect(json).to eql_json({
      outer: {
        inner: [
          {id: 1}
        ]
      },
      deferred: [
        {url: "/some_url?props_at=outer.inner.id%3D1", path: "outer.inner.id=1", type: "auto", failed: {title: "a", status: "failed", id: 1}}
      ]
    })
  end

  it "raises when a keyed array element has a failed value that isn't a Hash" do
    expect {
      render(<<~PROPS)
        json.outer do
          json.inner do
            opts = {
              defer: [:auto, failed: []],
              key: :id
            }
            json.array! [{id: 1}], opts do |item|
              json.foo 'bar'
            end
          end
        end
      PROPS
    }.to raise_error(ActionView::Template::Error, /failed must be a Hash when key: is set/)
  end
  it "keeps the failed value when the deferment is part of a cached subtree" do
    props = <<~PROPS
      json.outer do
        json.inner(cache: 'some_key') do
          json.greeting(defer: [:auto, failed: {status: 'failed', items: [1]}]) do
            json.foo 'hello world'
          end
        end
      end

      json.deferred json.deferred!
    PROPS

    expected = {
      outer: {
        inner: {
          greeting: {}
        }
      },
      deferred: [
        {url: "/some_url?props_at=outer.inner.greeting", path: "outer.inner.greeting", type: "auto", failed: {status: "failed", items: [1]}}
      ]
    }

    expect(render(props)).to eql_json(expected)
    expect(render(props)).to eql_json(expected)
  end
end
